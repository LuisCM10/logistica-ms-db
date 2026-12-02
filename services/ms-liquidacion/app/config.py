from pydantic_settings import BaseSettings
from sqlalchemy.engine import URL


class Settings(BaseSettings):
    DB_HOST: str = "db-liquidacion"
    DB_PORT: int = 5432
    DB_NAME: str = "db_liquidacion"
    DB_USER: str = "usr_ms_liquidacion"
    DB_PASSWORD: str
    INTERNAL_TOKEN: str = "cargopulse-local-demo"
    ENVIOS_URL: str = "http://ms-envios:8001"
    USR_AUDITOR: str | None = None
    PASS_AUDITOR: str | None = None

    def build_database_url(self, username: str, password: str) -> URL:
        return URL.create(
            "postgresql+psycopg",
            username=username,
            password=password,
            host=self.DB_HOST,
            port=self.DB_PORT,
            database=self.DB_NAME,
        )

    @property
    def database_url(self) -> URL:
        return self.build_database_url(self.DB_USER, self.DB_PASSWORD)


settings = Settings()
