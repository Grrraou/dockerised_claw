"""
Minimal OCR HTTP service. POST image (file or base64) to /ocr, get plain text.
Secrets and auth should be handled by Traefik or upstream if needed.
"""
import os
import base64
import tempfile
from io import BytesIO

import pytesseract
from flask import Flask, request, jsonify
from PIL import Image

app = Flask(__name__)


@app.route("/health")
def health():
    return jsonify({"status": "ok"})


@app.route("/ocr", methods=["POST"])
def ocr():
    lang = request.args.get("lang", "eng")
    image_data = None

    if request.files and "file" in request.files:
        f = request.files["file"]
        if f.filename:
            image_data = f.read()
    elif request.is_json and "image" in (request.json or {}):
        b64 = request.json.get("image")
        if isinstance(b64, str):
            image_data = base64.b64decode(b64)

    if not image_data:
        return jsonify({"error": "Provide image via form 'file' or JSON 'image' (base64)"}), 400

    try:
        img = Image.open(BytesIO(image_data))
        text = pytesseract.image_to_string(img, lang=lang)
        return jsonify({"text": text.strip()})
    except Exception as e:
        return jsonify({"error": str(e)}), 422


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "8080")))
