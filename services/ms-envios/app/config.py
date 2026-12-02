from pydantic_settings import BaseSettings
from sqlalchemy.engine import URL


class Settings(BaseSettings):
    DB_HOST: str = "db-envios"
    DB_PORT: int = 5432
    DB_NAME: str = "db_envios"
    DB_USER: str = "usr_ms_envios"
    DB_PASSWORD: str
    LIQUIDACION_URL: str = "http://ms-liquidacion:8000"
    LIQUIDACION_TIMEOUT: float = 5.0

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
