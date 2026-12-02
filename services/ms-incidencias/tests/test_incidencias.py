"""Unitarias con sesiones SQL y HTTP simuladas; sin PostgreSQL."""
import os
import unittest
from unittest.mock import MagicMock, patch
from fastapi import HTTPException
from sqlalchemy import create_engine
os.environ.setdefault('DB_PASSWORD','solo-pruebas')
with patch('sqlalchemy.create_engine',return_value=create_engine('sqlite://')):
    from app.routers import incidencias as api
from app.schemas import IncidenciaCreate

def result(method,value):
    m=MagicMock()
    if method in ('one','first','one_or_none'):getattr(m.mappings(),method).return_value=value
    else:getattr(m,method).return_value=value
    return m

class IncidenciasTests(unittest.TestCase):
    def setUp(self):
        self.db=MagicMock()
        self.payload=IncidenciaCreate(codigo_rastreo='GUIA-1001',id_transportista=1,id_tipo=2,descripcion='Paquete dañado')
        self.row={'id_incidencia':1,'codigo_rastreo':'GUIA-1001','estado':'ABIERTA'}
    @patch.object(api,'call')
    def test_crear_reserva_antes_de_confirmar(self,http):
        http.side_effect=[{'id_transportista':1,'estado_actual':'EN_RUTA'},{'reservada':True},{'sincronizada':True}]
        self.db.execute.side_effect=[MagicMock(),result('scalar_one_or_none',2),result('one',self.row),MagicMock(),result('one',{'bloqueada':True,'porcentaje':20})]
        out=api.crear_incidencia(self.payload,self.db)
        self.assertTrue(out['sincronizada']);self.assertEqual(self.db.commit.call_count,2)
        self.assertTrue(http.call_args_list[1].args[1].endswith('/reservar'))
        self.assertTrue(http.call_args_list[2].args[1].endswith('/confirmar'))
        self.assertEqual(http.call_args_list[2].kwargs['json']['porcentaje'],'20')
        self.assertEqual(http.call_args_list[1].kwargs['json']['token'],http.call_args_list[2].kwargs['json']['token'])
    @patch.object(api,'call')
    def test_fallo_reserva_no_guarda(self,http):
        http.side_effect=[{'id_transportista':1,'estado_actual':'EN_RUTA'},HTTPException(503,'offline')]
        self.db.execute.side_effect=[MagicMock(),result('scalar_one_or_none',2)]
        with self.assertRaises(HTTPException):api.crear_incidencia(self.payload,self.db)
        self.db.rollback.assert_called_once();self.db.commit.assert_not_called()
    @patch.object(api,'call')
    def test_fallo_confirmacion_preserva_local_y_reintento(self,http):
        http.side_effect=[{'id_transportista':1,'estado_actual':'ENTREGADO'},{},HTTPException(503,'offline')]
        self.db.execute.side_effect=[MagicMock(),result('scalar_one_or_none',2),result('one',self.row),MagicMock(),result('one',{'bloqueada':True,'porcentaje':20})]
        out=api.crear_incidencia(self.payload,self.db)
        self.assertFalse(out['sincronizada']);self.assertEqual(out['error'],'offline');self.assertEqual(self.db.commit.call_count,2)
    @patch.object(api,'call',return_value={'id_transportista':99,'estado_actual':'EN_RUTA'})
    def test_transportista_incorrecto(self,http):
        with self.assertRaises(HTTPException) as e:api.crear_incidencia(self.payload,self.db)
        self.assertEqual(e.exception.status_code,409);self.db.commit.assert_not_called()
    @patch.object(api,'call',return_value={})
    def test_resolver_ultima_conserva_multa(self,http):
        self.db.execute.side_effect=[result('scalar_one_or_none','GUIA-1001'),MagicMock(),result('one',self.row),result('one',{**self.row,'estado':'RESUELTA'}),MagicMock(),result('one',{'bloqueada':False,'porcentaje':20})]
        out=api.resolver_incidencia(1,self.db)
        self.assertTrue(out['sincronizada']);self.assertFalse(http.call_args.kwargs['json']['bloqueada']);self.assertEqual(http.call_args.kwargs['json']['porcentaje'],'20')
    @patch.object(api,'call',return_value={})
    def test_otras_incidencias_mantienen_retencion(self,http):
        self.db.execute.side_effect=[result('scalar_one_or_none','GUIA-1001'),MagicMock(),result('one',self.row),result('one',{**self.row,'estado':'RESUELTA'}),MagicMock(),result('one',{'bloqueada':True,'porcentaje':40})]
        api.resolver_incidencia(1,self.db)
        self.assertTrue(http.call_args.kwargs['json']['bloqueada'])
