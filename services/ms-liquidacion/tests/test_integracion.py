import os
import unittest
from unittest.mock import MagicMock,patch
from fastapi import HTTPException
from fastapi.testclient import TestClient
from sqlalchemy import create_engine
os.environ.setdefault('DB_PASSWORD','test')
os.environ.setdefault('USR_AUDITOR','usr_auditor')
os.environ.setdefault('PASS_AUDITOR','test')
with patch('sqlalchemy.create_engine',return_value=create_engine('sqlite://')):
    from app.main import app
    from app.routers import integracion as api
from app.schemas import OrdenCreate
class FinanceTests(unittest.TestCase):
    def test_operador_no_liquida(self):
        response=TestClient(app).post('/liquidaciones/generar',headers={'X-DB-Role':'operador','X-Role-Password':'operador-demo-2026'},json={'id_transportista':1})
        self.assertEqual(response.status_code,403)
    def test_endpoint_interno_protegido(self):
        response=TestClient(app).post('/internal/desde-entrega',headers={'X-DB-Role':'liquidador','X-Role-Password':'liquidador-demo-2026'},json={'codigo_rastreo':'ABC','id_transportista':1})
        self.assertEqual(response.status_code,403)
    @patch.object(api,'orden_actual',return_value={'id_orden':1,'id_transportista':1})
    def test_idempotencia(self,actual):
        db=MagicMock();self.assertEqual(api.crear_desde_entrega(OrdenCreate(codigo_rastreo='ABC',id_transportista=1),db)['id_orden'],1)
        db.commit.assert_called_once();self.assertEqual(db.execute.call_count,1)
    @patch.object(api,'orden_actual',return_value={'estado_pago':'LIQUIDADO'})
    def test_orden_liquidada_no_reserva(self,actual):
        db=MagicMock()
        with self.assertRaises(HTTPException) as e:api.reservar('ABC',api.Reserva(token='test'),db)
        self.assertEqual(e.exception.status_code,409);db.commit.assert_not_called()
    def test_retencion_pendiente(self):
        db=MagicMock();api.aplicar_estado(db,'ABC',{'porcentaje':20,'pendiente':True,'bloqueada':False});self.assertTrue(db.execute.call_args.args[1]['retenida'])
