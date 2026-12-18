"""Create a private PBKDF2 verifier for the Android build."""
from getpass import getpass
from hashlib import pbkdf2_hmac
from pathlib import Path
import secrets

path = Path(__file__).resolve().parents[1] / "signing" / "login.properties"
if path.exists():
    raise SystemExit("A verifier already exists. Move it aside first to change the password.")
password = getpass("Choose a password for Jayesh (12+ characters): ")
if len(password) < 12 or password != getpass("Confirm password: "):
    raise SystemExit("Password too short or confirmation did not match.")
salt = secrets.token_bytes(16)
key = pbkdf2_hmac("sha256", password.encode("utf-8"), salt, 600000, 32)
path.parent.mkdir(exist_ok=True)
with path.open("x", encoding="ascii") as output:
    output.write(f"salt={salt.hex()}\nverifier={key.hex()}\n")
print("Local login configured. Keep the signing directory private.")
