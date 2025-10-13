import sys
import os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import uvicorn
from api.asgi import asgi_app

if __name__ == "__main__":
    uvicorn.run(asgi_app, host="127.0.0.1", port=5000, reload=False)
