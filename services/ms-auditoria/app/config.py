from pydantic_settings import BaseSettings


class Settings(BaseSettings):
    """Configuracion de conexiones por rol sin credenciales dba_admin."""

    DB_PORT: int = 5432

    DB_ENVIOS_HOST: str = "db-envios"
    DB_ENVIOS_NAME: str = "db_envios"

    DB_LIQUIDACION_HOST: str = "db-liquidacion"
    DB_LIQUIDACION_NAME: str = "db_liquidacion"

    DB_INCIDENCIAS_HOST: str = "db-incidencias"
    DB_INCIDENCIAS_NAME: str = "db_incidencias"

    USR_AUDITOR: str = "usr_auditor"
    PASS_AUDITOR: str

    USR_MS_ENVIOS: str = "usr_ms_envios"
    PASS_MS_ENVIOS: str

    USR_MS_LIQUIDACION: str = "usr_ms_liquidacion"
    PASS_MS_LIQUIDACION: str

    USR_MS_INCIDENCIAS: str = "usr_ms_incidencias"
    PASS_MS_INCIDENCIAS: str


settings = Settings()
