"""Pruebas de la API con sesiones SQL simuladas; no requieren PostgreSQL."""
import os
import unittest
from unittest.mock import MagicMock, patch
from fastapi import HTTPException
from sqlalchemy import create_engine

os.environ.setdefault('DB_PASSWORD', 'solo-pruebas')
# Evita abrir un driver PostgreSQL durante la importación del módulo.
with patch('sqlalchemy.create_engine', return_value=create_engine('sqlite://')):
    from app.routers import incidencias as api
from app.schemas import IncidenciaCreate


def result(method, value):
    r = MagicMock()
    if method in ('first', 'one', 'one_or_none'):
        getattr(r.mappings(), method).return_value = value
    else:
        getattr(r, method).return_value = value
    return r


class IncidenciasTests(unittest.TestCase):
    def setUp(self):
        self.db = MagicMock()
        self.payload = IncidenciaCreate(codigo_rastreo='GUIA-1001', id_transportista=1,
                                       id_tipo=2, descripcion='Paquete dañado')
        self.row = {'id_incidencia': 1, 'codigo_rastreo': 'GUIA-1001', 'estado': 'ABIERTA'}

    @patch.object(api, 'cambiar_retencion')
    def test_crear_con_retencion(self, pago):
        self.db.execute.side_effect = [MagicMock(), result('first', {'requiere_bloqueo_pago': True}), result('one', self.row)]
        self.assertEqual(api.crear_incidencia(self.payload, self.db), self.row)
        pago.assert_called_once_with(api.settings.LIQUIDACION_URL, 'GUIA-1001', 'retener')
        self.db.commit.assert_called_once()

    @patch.object(api, 'cambiar_retencion')
    def test_crear_sin_retencion(self, pago):
        self.db.execute.side_effect = [MagicMock(), result('first', {'requiere_bloqueo_pago': False}), result('one', self.row)]
        api.crear_incidencia(self.payload, self.db)
        pago.assert_not_called()
        self.db.commit.assert_called_once()

    @patch.object(api, 'cambiar_retencion', side_effect=HTTPException(503, 'offline'))
    def test_rollback_si_falla_retencion(self, pago):
        self.db.execute.side_effect = [MagicMock(), result('first', {'requiere_bloqueo_pago': True}), result('one', self.row)]
        with self.assertRaises(HTTPException):
            api.crear_incidencia(self.payload, self.db)
        self.db.rollback.assert_called_once()
        self.db.commit.assert_not_called()

    @patch.object(api, 'cambiar_retencion')
    def test_resolver_ultima_incidencia(self, pago):
        self.db.execute.side_effect = [result('scalar_one_or_none', 'GUIA-1001'), MagicMock(),
            result('one_or_none', {**self.row, 'requiere_bloqueo_pago': True}),
            result('one', {**self.row, 'estado': 'RESUELTA'}), result('scalar_one', False)]
        api.resolver_incidencia(1, self.db)
        pago.assert_called_once_with(api.settings.LIQUIDACION_URL, 'GUIA-1001', 'liberar')
        self.db.commit.assert_called_once()

    @patch.object(api, 'cambiar_retencion')
    def test_no_liberar_si_hay_otra_incidencia_abierta(self, pago):
        self.db.execute.side_effect = [result('scalar_one_or_none', 'GUIA-1001'), MagicMock(),
            result('one_or_none', {**self.row, 'requiere_bloqueo_pago': True}),
            result('one', {**self.row, 'estado': 'RESUELTA'}), result('scalar_one', True)]
        api.resolver_incidencia(1, self.db)
        pago.assert_not_called()
        self.db.commit.assert_called_once()
