"""
Encrypted file storage service.
The server stores encrypted blobs — it never has the decryption key.
True E2EE: keys live only on the client (Flutter app).
"""
import base64
import hashlib
import os
from pathlib import Path
from utils.config import settings
from utils import database as db

STORAGE_PATH = Path(settings.storage_dir) / "encrypted_pdfs"
STORAGE_PATH.mkdir(parents=True, exist_ok=True)


def store_encrypted_pdf(
    candidate_id: str,
    encrypted_data_b64: str,
    iv_b64: str,
    auth_tag_b64: str,
    key_hint: str
) -> dict:
    """
    Store an AES-256-GCM encrypted PDF blob.
    Server NEVER sees the decryption key — pure E2EE.

    encrypted_data_b64: base64(AES-GCM ciphertext)
    iv_b64: base64(12-byte IV/nonce)
    auth_tag_b64: base64(16-byte GCM auth tag)
    key_hint: encrypted key hint (e.g., encrypted with HR's public key)
    """
    try:
        encrypted_bytes = base64.b64decode(encrypted_data_b64)
    except Exception as e:
        raise ValueError(f"Invalid base64 encrypted data: {e}")

    # Integrity fingerprint of the ciphertext (not the plaintext)
    cipher_hash = hashlib.sha256(encrypted_bytes).hexdigest()

    # Store encrypted blob to disk
    file_path = STORAGE_PATH / f"{candidate_id}.enc"
    with open(file_path, "wb") as f:
        f.write(encrypted_bytes)

    # Store metadata (everything except the key)
    meta = {
        "candidate_id": candidate_id,
        "iv": iv_b64,
        "auth_tag": auth_tag_b64,
        "key_hint": key_hint,
        "cipher_hash": cipher_hash,
        "file_size": len(encrypted_bytes),
        "file_path": str(file_path)
    }
    db.store_encrypted_file_meta(candidate_id, meta)

    return {
        "stored": True,
        "candidate_id": candidate_id,
        "cipher_hash": cipher_hash,
        "size_bytes": len(encrypted_bytes)
    }


def get_encrypted_pdf_meta(candidate_id: str) -> dict:
    """Return metadata needed by client to reconstruct/decrypt the file."""
    meta = db.get_encrypted_file_meta(candidate_id)
    if not meta:
        return None
    # Return everything except file_path (internal detail)
    return {k: v for k, v in meta.items() if k != "file_path"}


def get_encrypted_pdf_bytes(candidate_id: str) -> bytes:
    """Return the raw encrypted bytes so client can download and decrypt."""
    file_path = STORAGE_PATH / f"{candidate_id}.enc"
    if not file_path.exists():
        return None
    with open(file_path, "rb") as f:
        return f.read()


def verify_cipher_integrity(candidate_id: str, provided_hash: str) -> bool:
    """Verify the stored ciphertext hasn't been tampered with."""
    file_path = STORAGE_PATH / f"{candidate_id}.enc"
    if not file_path.exists():
        return False
    with open(file_path, "rb") as f:
        actual_hash = hashlib.sha256(f.read()).hexdigest()
    return actual_hash == provided_hash
