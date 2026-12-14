"""MDPay Merchant API клиент.
  * POST /api/merchant                  — нэхэмжлэл үүсгэнэ (qr_code, payment_url буцаана)
  * GET  /api/merchant?invoice_id=<id>  — төлөв шалгана (PENDING / PAID …)
Хүсэлт бүр `Authorization: Bearer <MDPAY_API_KEY>` толгойтой явна.
"""
import json
import os
import urllib.error
import urllib.parse
import urllib.request


class MDPayError(Exception):
    pass


def _base_url():
    return os.getenv('MDPAY_BASE_URL', 'https://mdpay-web.vercel.app').rstrip('/')


def _request(method, path, body=None):
    api_key = os.getenv('MDPAY_API_KEY')
    if not api_key:
        raise MDPayError('MDPAY_API_KEY .env файлд алга.')
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(_base_url() + path, data=data, method=method)
    req.add_header('Authorization', f'Bearer {api_key}')
    req.add_header('Accept', 'application/json')
    if data is not None:
        req.add_header('Content-Type', 'application/json')
    try:
        with urllib.request.urlopen(req, timeout=15) as res:
            return json.loads(res.read() or b'{}')
    except urllib.error.HTTPError as e:
        try:
            payload = json.loads(e.read() or b'{}')
        except ValueError:
            payload = {}
        raise MDPayError(payload.get('error') or f'MDPay алдаа ({e.code}).') from e
    except (urllib.error.URLError, TimeoutError) as e:
        raise MDPayError('MDPay сервертэй холбогдож чадсангүй.') from e


def pay_url(invoice_id):
    """Төлөх хуудас үргэлж үндсэн домэйн (MDPAY_BASE_URL) дээр байна.
    Merchant API-ийн буцаадаг payment_url нь Vercel preview домэйн байж болдог."""
    return f'{_base_url()}/pay/{invoice_id}'


def create_invoice(amount, description, reference):
    """Returns: invoice_id, status, payment_url, qr_code (PNG data URI), expires_at…"""
    return _request('POST', '/api/merchant', {
        'amount': int(amount),
        'description': description,
        'reference': reference,
    })


def get_status(invoice_id):
    """Returns: invoice_id, status, paid, paid_at, reference."""
    query = urllib.parse.urlencode({'invoice_id': invoice_id})
    return _request('GET', f'/api/merchant?{query}')


def invoice_state(status):
    """PAID / CANCELLED / EXPIRED / PENDING."""
    if status.get('paid') or status.get('status') == 'PAID':
        return 'PAID'
    return status.get('status') or 'PENDING'
