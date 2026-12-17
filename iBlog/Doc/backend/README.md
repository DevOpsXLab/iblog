# Backend hujjatlari

| Fayl | Mazmuni |
|---|---|
| [TECHNICAL.md](TECHNICAL.md) | Arxitektura, biznes-logika, ruxsatlar, fon vazifalari, kesh, konventsiyalar, konfiguratsiya |
| [DATABASE.md](DATABASE.md) | ER diagrammalar (Mermaid), ON DELETE qoidalari, indekslar, Redis kalitlari |
| [API.md](API.md) | Barcha 133 endpoint: parametrlar, body sxemalari, javob kodlari, manba fayl |
| [openapi.json](openapi.json) | OpenAPI 3.0 spec — Postman/Insomnia'ga import, Swagger Editor yoki codegen uchun |

Jonli API konsol: ishlab turgan serverda `http://localhost:8080/api/docs/`.

## Yangilash

`openapi.json` manba koddan Spector bilan yaratiladi (handler doc-komentariyalari — haqiqat manbai):

```bash
cd Backend/monolith/golang
go run github.com/bakhod1r/spector/cmd/spector -dir . -o ../../../Doc/backend/openapi.json
```

So'ng `cd Doc/backend && python3 gen_api_md.py` — `API.md` qayta yaratiladi. DB sxema o'zgarsa (`migrations/`), `DATABASE.md` ni qo'lda yangilang.
