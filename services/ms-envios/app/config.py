from pydantic_settings import BaseSettings
from sqlalchemy.engine import URL


class Settings(BaseSettings):
    DB_HOST: str = "db-envios"
    DB_PORT: int = 5432
    DB_NAME: str = "db_envios"
    DB_USER: str = "usr_ms_envios"
    DB_PASSWORD: str
    USR_AUDITOR: str = "usr_auditor"
    PASS_AUDITOR: str = "pass_auditor_2026"
    INTERNAL_TOKEN: str = "cargopulse-local-demo"
    LIQUIDACION_URL: str = "http://ms-liquidacion:8000"

    @property
    def database_url(self) -> URL:
        return URL.create(
            "postgresql+psycopg",
            username=self.DB_USER,
            password=self.DB_PASSWORD,
            host=self.DB_HOST,
            port=self.DB_PORT,
            database=self.DB_NAME,
        )


settings = Settings()
