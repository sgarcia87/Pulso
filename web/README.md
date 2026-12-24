# Pulso Web 1.5

Monitor experimental de uso personal. Puede equivocarse o quedarse sin señal. No se ha validado con un dispositivo de referencia ni con cámaras de todos los sistemas. No se debe usar para diagnóstico, para evaluar a terceros ni para tomar decisiones médicas.

## Primer uso

1. Abre [Pulso Web](https://sgarcia87.github.io/Pulso/) en tu navegador. Si has generado la copia autónoma, abre `Pulso.html`. El archivo incluye el detector, el modelo y el resto de los recursos.
2. En Ajustes de cámara puedes comprobar la compatibilidad antes de pedir acceso a la webcam. Si un visor integrado restringe la cámara, abre el enlace de GitHub Pages directamente en el navegador. Si un navegador bloquea los archivos locales, utiliza el enlace HTTPS o el servidor local de abajo.
3. Pulsa Iniciar medición y permite el uso de la cámara. No se solicita micrófono. Apoya el dispositivo y busca luz frontal uniforme. Mantén visibles ambas mejillas, la frente y el pecho.
4. Si hay varias personas, pulsa tu recuadro. Si entra alguien más, se sigue la posición del rostro seleccionado. Al cruzarse o perderse la referencia puede ser necesario volver a elegir. No identifica personas. El seguimiento geométrico puede fallar, sobre todo si dos caras ocupan el mismo sitio.
5. Con buena señal, el pulso comienza a partir de unos 13 segundos y se vuelve a calcular cada segundo. «Última válida» lleva la antigüedad de la cifra. El cálculo usa varios segundos de vídeo, de modo que un cambio puede mostrarse con retraso.
6. Las dos gráficas se ven en paralelo. A la izquierda puedes elegir entre el último minuto, los últimos cinco minutos o la sesión completa. A la derecha, el gráfico azul muestra los últimos 12 segundos del movimiento vertical de la zona de la ropa, suavizado durante 0,7 s. Si falta señal, la curva se interrumpe. Otros movimientos también pueden verse en la línea. La cifra de respiraciones por minuto requiere unos 20 segundos de movimiento visible en la ropa. «Elegir zona» permite tocar una costura o el cuello de la camiseta. La variabilidad óptica (PRV, RMSSD) requiere 30 segundos y una captura de calidad suficiente.
7. Mientras mides, deja la página visible. Al ocultarla o pulsar Detener se apaga la cámara. El historial conserva en memoria las lecturas aceptadas de cada sesión. Exporta el CSV antes de recargar o cerrar. Las pérdidas de señal dejan huecos y las simulaciones quedan excluidas. El CSV usa punto y coma y fechas en UTC.

En «Probar sin cámara», elige uno de los dos rostros. Las señales artificiales tienen frecuencias centrales de 72 y 96 ppm, con respiraciones a 15 y 18 por minuto. Los dibujos son esquemáticos y la selección se simula. El cálculo de las cifras sí usa muestras y movimientos generados. Una prueba sintética no mide la precisión en personas.

## Máscara de pulso

Al elegir un rostro verás una máscara translúcida de color rojo coral en las mejillas y la frente. Cuando hay una lectura en directo, las zonas aceptadas se iluminan al detectar un pico óptico y recuperan su tono de base. La confirmación del pico introduce un pequeño retraso y el movimiento puede alterar la señal. El efecto se detiene con «Última válida» y no influye en el cálculo de las ppm.

Para ocultar las marcas, abre **Ajustes de cámara** y desactiva **Mostrar las zonas de medición**. Si el navegador comunica que prefieres reducir el movimiento, la máscara conserva un tono fijo.

## Recuperación de la cámara

La imagen en directo se muestra de forma independiente al análisis. Si el navegador no envía avisos o repite las marcas de tiempo, Pulso comprueba si cambian los píxeles y puede usar el reloj local. Las imágenes duplicadas no cuentan como muestras nuevas.

Si deja de llegar vídeo, Pulso intenta reanudar la misma cámara y aligerar la captura. Tras un corte largo puede pedirte que vuelvas a elegir tu rostro. Si pasan 12 segundos sin imágenes nuevas, se apaga la cámara. «Copiar diagnóstico» sigue disponible tras el corte y permite revisar el motivo sin incluir imágenes ni pulsaciones.

## Funcionamiento y privacidad

Todo el análisis se ejecuta en el navegador. El programa no graba, sube ni almacena vídeo en disco. La versión alojada descarga los archivos de la aplicación al abrirla y al iniciar el detector. La versión autónoma incluye estos archivos. El diagnóstico se copia solo cuando se pulsa el botón y excluye imágenes y cifras de pulso. Protege los CSV que decidas guardar.

El detector MediaPipe localiza ojos, boca y caja facial. El cálculo compara las variaciones de color de varias zonas, con los métodos POS y relación verde/rojo. Comprueba coincidencia, señal de fondo, movimiento y continuidad. La imagen conserva el encuadre completo. La respiración compara flujo óptico de la ropa con zonas de control. El resultado depende de iluminación, compresión, velocidad de captura, movimiento, distancia y contraste.

## Código y pruebas

El directorio `docs` contiene la web estática con sus dependencias. Los avisos y licencias están en [docs/vendor](../docs/vendor/). No se necesitan librerías externas para servirla.

Desde la raíz del repositorio, con Python 3 instalado, ejecuta `python3 -m http.server 8162 --bind 127.0.0.1 --directory docs`. En Windows se puede usar `py -3` en lugar de `python3`. Abre http://127.0.0.1:8162/ en el mismo equipo. Para servirla desde otro dispositivo se necesita un alojamiento HTTPS con cámara permitida y soporte para módulos JavaScript y WebAssembly.

Pruebas reproducibles con Node.js 20 o posterior mediante `node --test web/tests/test.cjs`. Para reconstruir la página autónoma se usa `python3 web/offline.py Pulso.html`. La copia autónoma usa WebAssembly sin SIMD y el mismo modelo local.
