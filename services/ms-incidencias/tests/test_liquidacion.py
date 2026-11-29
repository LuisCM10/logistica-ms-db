import unittest
from unittest.mock import patch
import httpx
from fastapi import HTTPException
from app.liquidacion import cambiar_retencion


class LiquidacionTests(unittest.TestCase):
    @patch('app.liquidacion.httpx.patch')
    def test_retener_y_liberar(self, request):
        for accion in ('retener', 'liberar'):
            url = f'http://ms-liquidacion:8000/ordenes/GUIA-1001/{accion}'
            request.return_value = httpx.Response(200, request=httpx.Request('PATCH', url))
            cambiar_retencion('http://ms-liquidacion:8000', 'GUIA-1001', accion)
            request.assert_called_with(url, timeout=5.0)

    @patch('app.liquidacion.httpx.patch')
    def test_orden_inexistente(self, request):
        request.return_value = httpx.Response(404, request=httpx.Request('PATCH', 'http://test'))
        with self.assertRaises(HTTPException) as ctx:
            cambiar_retencion('http://test', 'GUIA-1001', 'retener')
        self.assertEqual(ctx.exception.status_code, 409)

    @patch('app.liquidacion.httpx.patch', side_effect=httpx.ConnectError('offline'))
    def test_servicio_caido(self, request):
        with self.assertRaises(HTTPException) as ctx:
            cambiar_retencion('http://test', 'GUIA-1001', 'liberar')
        self.assertEqual(ctx.exception.status_code, 503)

    @patch('app.liquidacion.httpx.patch')
    def test_error_remoto(self, request):
        request.return_value = httpx.Response(500, request=httpx.Request('PATCH', 'http://test'))
        with self.assertRaises(HTTPException) as ctx:
            cambiar_retencion('http://test', 'GUIA-1001', 'retener')
        self.assertEqual(ctx.exception.status_code, 502)
