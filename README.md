# FotoDesc
Gestión de metadatos de imágenes: descripción, latitud, longitud, dirección, fecha, hora, etc. Pensada para el uso con lectores de pantalla.

Soy una persona, que a pesar de a penas tener resto visual, le gusta la fotografía y guardar recuerdos de los viajes.

De esto surgió una conversación con mi amigo Ramón Corominas que gracias a sus muchos conocimientos, entre otras cosas en Python, me preparó una mini app para que desde el menú de aplicaciones, al estar situado encima de un archivo JPG, pudiera añadirle una descripción que se guarda directamente en la imagen.

Si esta imagen se comparte mediante correo electrónico o de cualquier otra forma que no sea Whatsapp (Telegram no lo se porque no es accesible para ciegos al menos en iOS y no lo he probado), esta descripción se mantiene, con lo que es posible tener tus fotos en tu dispositivo móvil descritas.

Se que en iOS existe una manera para añadirle descripción a las imágenes, pero es bastante engorrosa y está muy escondida.

Basándome en esta idea de mi amigo Ramón y con la ayuda de Chat GPT y alguna otra persona por ahí, he conseguido realizar esta aplicación que permite ya no solo la edición de la descripción, si no la edición de la geolocalización mediante los datos de latitud y longitud, además de obtener una descripción automática utilizando la API de Open AI.

Gracias, Ramón y al resto de personas que han contribuido en que esto sea funcional y sirva.

## Ejecutarla desde el código

Hace falta Python 3.9 o posterior.

```
python -m venv .venv
.venv\Scripts\activate        (en Mac: source .venv/bin/activate)
pip install -r requirements.txt
python fotodesc.py
```

Para pasar las pruebas: `pip install -r requirements-desarrollo.txt` y después `python -m pytest`.

## Estructura

- `fotodesc.py`: arranque.
- `logica/`: metadatos de las fotos y coordenadas. No depende de la interfaz y tiene sus pruebas en `logica/pruebas/`.
- `ia/`: la petición de descripción al servicio de IA, con pruebas en `ia/pruebas/`.
- `interfaz/`: ventanas y diálogos.

## Versión portable para Windows

Se descarga de la página de versiones de GitHub: es un `.zip` que se descomprime donde se quiera y se abre con `FotoDesc.exe`, sin instalar nada ni tener Python.

La genera GitHub Actions (`.github/workflows/windows.yml`, con `empaquetado/windows.spec`) al subir una etiqueta como `v2.0`, y la deja en un borrador de versión hasta que se publica a mano. También se puede lanzar desde la pestaña Actions para obtener el `.zip` de prueba sin crear versión.

El ejecutable no va firmado: la primera vez Windows avisa con «Windows protegió su PC». Se abre con «Más información» y «Ejecutar de todos modos».
