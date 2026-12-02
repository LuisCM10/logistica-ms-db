import os
import unittest
from unittest.mock import MagicMock,patch
from fastapi import HTTPException
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
os.environ.setdefault('DB_PASSWORD','test')
with patch('sqlalchemy.create_engine',return_value=create_engine('sqlite://')):
    from app.main import app
    from app.routers import guias
from app.schemas import GuiaCreate
from pydantic import ValidationError

def row(value):
    m=MagicMock();m.mappings().first.return_value=value;return m
class EnviosTests(unittest.TestCase):
    def test_autenticacion(self):
        client=TestClient(app)
        self.assertEqual(client.get('/auth/session').status_code,401)
        self.assertEqual(client.get('/auth/session',headers={'X-DB-Role':'operador','X-Role-Password':'wrong'}).status_code,401)
        self.assertEqual(client.get('/auth/session',headers={'X-DB-Role':'operador','X-Role-Password':'operador-demo-2026'}).status_code,200)
    def test_auditor_no_escribe(self):
        response=TestClient(app).post('/bodegas',headers={'X-DB-Role':'auditor','X-Role-Password':'auditor-demo-2026'},json={'nombre':'Test','ciudad':'Cali','capacidad_maxima':1})
        self.assertEqual(response.status_code,403)
    def test_schema_rechaza_entregado_inicial(self):
        with self.assertRaises(ValidationError):GuiaCreate(codigo_rastreo='ABC',id_bodega_origen=1,id_bodega_destino=1,id_transportista=1,peso_kg=1,volumen_m3=.1,estado_actual='ENTREGADO',fecha_entrega_estimada='2027-01-01T10:00:00')
    @patch.object(guias,'notificar_entrega_liquidacion')
    @patch.object(guias,'datos_guia')
    def test_reintento_persistente(self,datos,notificar):
        db=MagicMock();db.execute.side_effect=[row({'sincronizada':False}),MagicMock()]
        datos.return_value={'codigo_rastreo':'ABC','id_transportista':1,'origen_ciudad':'Cali','destino_ciudad':'Cali','peso_kg':1,'volumen_m3':.1,'express':False}
        notificar.side_effect=HTTPException(503,'offline')
        self.assertFalse(guias.sincronizar_entrega(db,1)['sincronizada']);db.commit.assert_called_once()
        db=MagicMock();db.execute.side_effect=[row({'sincronizada':False}),MagicMock()];notificar.side_effect=None
        self.assertTrue(guias.sincronizar_entrega(db,1)['sincronizada'])
    @patch.object(guias,'notificar_entrega_liquidacion')
    def test_no_duplica_evento_confirmado(self,notificar):
        db=MagicMock();db.execute.return_value=row({'sincronizada':True})
        self.assertTrue(guias.sincronizar_entrega(db,1)['sincronizada']);notificar.assert_not_called()
