# Pulso

Lectura del pulso y respiración usando webcam.

**[Abrir Pulso Web](https://sgarcia87.github.io/Pulso/)** · **[Descargar Pulso para Mac](https://github.com/sgarcia87/Pulso/raw/refs/heads/main/descargas/Pulso_Mac.zip)**

Pulso estima las pulsaciones por minuto a partir de los pequeños cambios de color del rostro y sigue el movimiento del pecho para estimar la respiración. Las dos gráficas se actualizan en paralelo. Una máscara de color rojo coral sobre las mejillas y la frente se ilumina con cada pico óptico detectado. Si la lectura se interrumpe, el brillo se detiene. El vídeo se procesa en tu dispositivo, sin grabarlo ni enviarlo a un servidor.

| Versión | Para empezar |
| --- | --- |
| [Web 1.5](https://sgarcia87.github.io/Pulso/) | Abre la página en el navegador. Elige **Probar sin cámara** para explorar las gráficas con datos simulados. [Guía web](web/README.md) |
| [Mac 0.13](https://github.com/sgarcia87/Pulso/raw/refs/heads/main/descargas/Pulso_Mac.zip) | Para Mac con chip de Apple y macOS 14 o posterior. Descomprime el ZIP y mueve `Pulso.app` a Aplicaciones. [Guía para Mac](macos/LEEME.txt) |

La aplicación para Mac tiene firma local y carece de notarización de Apple. Si macOS bloquea la descarga, puedes [compilarla desde el código fuente](macos/TECNICA.md) o usar la versión web.

## Primera medición

1. Coloca la cámara a la altura de los ojos, con luz frontal uniforme. Deja visibles la cara y la parte alta del pecho.
2. Pulsa **Iniciar medición** y permite el acceso a la cámara. Si aparecen varias caras, selecciona tu recuadro.
3. Mantén una postura estable. La primera lectura de pulso suele tardar unos 13 segundos con buena señal. Para la respiración hacen falta unos 20 segundos de movimiento visible.
4. Si aparece **Última válida**, la cifra corresponde a una lectura anterior. Fíjate en su antigüedad. La gráfica deja un hueco hasta que vuelve la señal.
5. Pulsa **Detener** al terminar. Si quieres conservar tus lecturas, expórtalas a CSV desde **Historial** antes de cerrar o recargar.

> **Uso personal y experimental.** La luz, la cámara, la ropa y el movimiento pueden alterar las estimaciones. Pulso carece de validación clínica. No lo uses para tomar decisiones médicas ni para evaluar a otras personas.

## Código y pruebas

La carpeta [docs](docs/) contiene la web estática y sus [dependencias y licencias](docs/vendor/NOTICE.txt). GitHub Pages sirve su contenido desde la raíz de la rama [gh-pages](https://github.com/sgarcia87/Pulso/tree/gh-pages). La carpeta [macos](macos/) contiene el código Swift, las pruebas y las instrucciones de compilación.

Desde la raíz del repositorio puedes ejecutar las pruebas web con Node.js 20 o posterior y abrir una copia local con Python 3.

```sh
node --test web/tests/test.cjs
python3 -m http.server 8162 --bind 127.0.0.1 --directory docs
```

Abre [Pulso en tu equipo](http://127.0.0.1:8162/). Para crear un HTML autónomo con los recursos de la aplicación, ejecuta `python3 web/offline.py Pulso.html`.

En un Mac compatible con las herramientas de línea de comandos de Xcode y el SDK de macOS 14 o posterior, ejecuta las pruebas y genera `macos/Codigo/dist/Pulso.app` con estas órdenes.

```sh
bash macos/Codigo/test.sh
bash macos/Codigo/build.sh
```

## Verificar la descarga de Mac

La huella SHA-256 de [Pulso_Mac.zip](descargas/Pulso_Mac.zip) para la versión 0.13 es `2f14a001d1e82ff2f94d66c4aae8ed5cc30867055866bd8bbb312b0ec2f0e5e8`. Para comprobarla, abre Terminal en la carpeta de la descarga y ejecuta `shasum -a 256 Pulso_Mac.zip`.
