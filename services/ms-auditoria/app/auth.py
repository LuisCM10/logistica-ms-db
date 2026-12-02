import os
import secrets
from fastapi.responses import JSONResponse
from fastapi.openapi.utils import get_openapi

PASSWORDS = {"operador": os.getenv("ROLE_OPERADOR_PASSWORD", "operador-demo-2026"),
             "liquidador": os.getenv("ROLE_LIQUIDADOR_PASSWORD", "liquidador-demo-2026"),
             "auditor": os.getenv("ROLE_AUDITOR_PASSWORD", "auditor-demo-2026")}
TOKEN = os.getenv("INTERNAL_TOKEN", "cargopulse-local-demo")

def same(a,b):
    return secrets.compare_digest(a.encode("utf-8"), b.encode("utf-8"))

def install_auth(app):
    def schema():
        if app.openapi_schema:
            return app.openapi_schema
        spec=get_openapi(title=app.title,version=app.version,routes=app.routes,servers=app.servers)
        schemes=spec.setdefault("components",{}).setdefault("securitySchemes",{})
        schemes["Perfil"]={"type":"apiKey","in":"header","name":"X-DB-Role"}
        schemes["ClavePerfil"]={"type":"apiKey","in":"header","name":"X-Role-Password"}
        for path,methods in spec.get("paths",{}).items():
            if path.startswith("/internal/"):
                continue
            for method,operation in methods.items():
                if method in ("get","post","patch","put","delete") and path!="/health":
                    operation["security"]=[{"Perfil":[],"ClavePerfil":[]}]
        # Keep the internal integration contracts out of the public schema.
        spec["paths"]={k:v for k,v in spec.get("paths",{}).items() if not k.startswith("/internal/")}
        app.openapi_schema=spec
        return spec
    app.openapi=schema
    @app.middleware("http")
    async def authenticate(request, call_next):
        path=request.scope.get("path",request.url.path)
        root=request.scope.get("root_path", "")
        if root and path.startswith(root + "/"):
            path=path[len(root):]
        if path in ("/health", "/docs", "/openapi.json", "/redoc") or request.method=="OPTIONS":
            return await call_next(request)
        internal=request.headers.get("X-Internal-Token", "")
        if internal and same(internal,TOKEN) and (path.startswith("/internal/") or (request.method=="GET" and path=="/transportistas")):
            return await call_next(request)
        role=request.headers.get("X-DB-Role", "").strip().lower()
        password=request.headers.get("X-Role-Password", "")
        if role not in PASSWORDS or not password or not same(password,PASSWORDS[role]):
            return JSONResponse(status_code=401,content={"detail":"Credenciales del perfil incorrectas o ausentes"})
        return await call_next(request)
