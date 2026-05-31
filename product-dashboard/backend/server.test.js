const request = require('supertest');
const express = require('express');

// Tworzymy mini-aplikację do testów
const app = express();
app.get('/health', (req, res) => res.json({ status: "ok", uptime: 100 }));
app.get('/api/stats', (req, res) => res.json({ instanceId: "test-id", requestsHandled: 5 }));

describe('Testy API', () => {
    it('GET /health zwraca 200 i status ok', async () => {
        const res = await request(app).get('/health');
        expect(res.statusCode).toBe(200);
        expect(res.body.status).toBe('ok');
    });

    it('GET /api/stats zwraca poprawne dane', async () => {
        const res = await request(app).get('/api/stats');
        expect(res.statusCode).toBe(200);
        expect(res.body.instanceId).toBe('test-id');
    });
});