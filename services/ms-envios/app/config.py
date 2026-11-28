from pydantic_settings import BaseSettings

class Settings(BaseSettings):
    DB_HOST: str = "db-envios"
    DB_PORT: int = 5432
    DB_NAME: str = "db_envios"
    DB_USER: str = "usr_ms_envios"
    DB_PASSWORD: str = "pass_evios_2026"
    LIQUIDACION_URL: str = "http://ms-liquidacion:8002"
    
    @property
    def database_url(self) -> str:
        return (
            f"postgresql+psycopg://{self.DB_USER}:{self.DB_PASSWORD}"
            f"@{self.DB_HOST}:{self.DB_PORT}/{self.DB_NAME}"
        )
        
settings = Settings()