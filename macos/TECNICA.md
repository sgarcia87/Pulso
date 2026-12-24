# Pulso 0.13

Pulso sigue estimando las ppm una vez por segundo, con una primera ventana de 12 segundos. La versión 0.13 conserva la recuperación de señal y muestra el encuadre completo de la cámara. Cuando faltan datos suficientes, mantiene la última cifra en gris con su antigüedad. Solo las lecturas aceptadas pasan al historial.

## Máscara de pulso

La máscara se dibuja en una capa sobre la imagen. El tono rojo coral se difumina hacia los bordes y se ilumina en el centro de cada zona. Se orienta con la línea entre las mejillas y usa los centros de las zonas de muestreo. Las regiones grises se excluyen del brillo. Con la opción de accesibilidad «Reducir movimiento» el color es estático.

Con una lectura vigente, `BeatLight` procesa las muestras de las regiones aceptadas. Elimina la tendencia de los cocientes de color y suaviza la señal en función de la cadencia de la cámara. Un valle seguido de una cresta y un descenso suficiente produce un destello. Las ppm ajustan el suavizado y el tiempo mínimo entre picos. No generan pulsos por temporizador. El filtrado introduce un pequeño retraso y puede omitir picos o responder al movimiento. El efecto es visual y no interviene en la estimación ni en el historial.

## Continuidad y encuadre

**Destellos.** Una vez establecido el seguimiento, un salto de brillo, color o saturación puede pausar la adquisición durante menos de 155 ms desde la última muestra útil. Los fotogramas rechazados quedan fuera de la serie. Para conservar el tramo, la señal debe volver a tiempo, sin cambio de persona ni pérdida prolongada del encuadre. Si la interrupción supera los límites, se inicia una nueva ventana. Las reglas de continuidad de la PRV siguen siendo independientes.

**Comprobación de los últimos 9 s.** Si los cálculos principales fallan y hay una referencia reciente, se busca un pico nuevo en toda la banda. Se comparan las oscilaciones de dos zonas, su fase en la parte reciente, la señal de color y el canal verde del conjunto de regiones útiles. Se exigen controles de fondo y movimiento. La frecuencia final de esta vía promedia las dos estimaciones espectrales actuales y debe quedar a un máximo de 3 ppm de la referencia. Estas lecturas no renuevan por sí mismas la referencia.

**Recuperación tras una pausa.** Tras una lectura aceptada en el mismo tramo y unos dos segundos sin dato nuevo, se comprueba si los últimos 6 s ofrecen una señal clara. Deben estar disponibles las tres zonas. POS, el cociente verde/rojo y el verde de cada región deben respaldar la frecuencia. También se comprueban la fase, la energía, el movimiento y el fondo. Al caducar la referencia, la vía de 7 s puede recuperar la medición si las tres zonas coinciden y hay una segunda estimación compatible. Estas vías no adelantan la primera lectura. El diagnóstico recoge la antigüedad del resultado, los motivos de los últimos análisis y el recuento de pausas breves de luz.

**Plano fijo.** El vídeo se ajusta al tamaño disponible manteniendo la proporción de la cámara. El encuadre es independiente del rostro, del pecho y de la calidad de la lectura. Los indicadores y botones comparten las coordenadas del vídeo reflejado. Se mantienen los cálculos de pulso y respiración de la versión 0.10.

## Cambios de la versión 0.9

**Reflejos.** Dentro de cada elipse se excluyen del promedio facial los píxeles con algún canal superior a 249 o verde inferior a 10 sobre 255. Debe quedar más de la mitad del peso del área y más de 60 píxeles ponderados útiles. Un brillo local puede dejar suficientes datos del resto de la piel. Si la mayoría de dos regiones está saturada se indica que hay que apartar la luz directa.

**Pérdidas muy breves.** Si una región pierde señal y las otras dos siguen visibles, se permite interpolar su color entre dos observaciones válidas de exposición parecida, separadas por un máximo de 165 ms. Se limita la duración estimada de los huecos a 240 ms por región y ventana. No se extrapolan los extremos. Estas correcciones no alteran las muestras originales, los intervalos de la PRV ni los valores del historial.

**Contraste de color.** Si POS no proporciona una lectura y no hay un veto, se prueba el logaritmo del cociente entre verde y rojo. Se exigen coincidencia en frecuencia y fase en dos o más zonas, respaldo en el verde y comprobaciones de movimiento, fondo y consistencia temporal. Se comprueba también si una modulación del rojo domina sin apoyo del verde. Para iniciar las ppm por contraste hace falta una segunda estimación compatible.

**Señal débil.** Si los dos cálculos de 12 s fallan sin un veto, se intenta integrar 18 s continuos hasta el fotograma actual. Se reutilizan las muestras que ya están en memoria. Además del análisis de las dos mitades de ese tramo, se exige que los últimos 7 s respalden la frecuencia en dos regiones y que no haya conflicto con el movimiento ni el fondo. Esta vía puede retrasar la primera lectura. No se copia el valor anterior para rellenar un hueco.

**Diagnóstico.** El botón copia bajo petición el último resumen técnico. Para los análisis completos se incluye la cadencia media, intervalo máximo, cobertura por región y del fondo en los últimos 12 s, brillo y proporción mediana de reflejos del último fotograma y recuento de motivos de hasta 12 análisis del tramo. Si la exposición impide recoger los 12 s se ofrece un aviso breve. El informe no contiene coordenadas, imágenes, series de color, frecuencia de pulso, variabilidad ni respiración. El portapapeles de macOS permanece bajo control del usuario. La aplicación no transmite el informe.

## Captura y procesamiento

AVFoundation proporciona vídeo BGRA con tiempos de captura. Vision localiza las caras y las regiones de la frente y de las dos mejillas. La posición de los ojos y de la boca orienta las regiones de muestreo. Core Image sirve de alternativa si Vision no está disponible. La aplicación no identifica a la persona ni comprueba si el rostro es real.

La geometría se actualiza a partir de 150 ms en reposo y de 61 ms al detectar movimiento, según la cadencia real de la cámara. La posición se suaviza más en reposo. Durante un gesto se sigue el desplazamiento de la cara y se predice su posición hasta 75 ms entre observaciones, con un límite del 4 % del tamaño facial en cada eje. La línea que une los ojos permite adaptar la posición de las regiones al giro. Los bordes de las elipses tienen un peso gradual. Se toman muestras de color en cada fotograma procesado. Tras 1,4 segundos de estabilización, se necesitan 12 segundos de señal para la primera estimación. El motor calcula el pulso cada segundo. Las ventanas se solapan y cada resultado resume un intervalo.

Se promedian los valores RGB de las tres regiones, se remuestrean a 25 Hz y se aplica la proyección POS en ventanas solapadas de 1,6 s. Se filtra la señal y se busca el pico espectral entre 42 y 180 ppm, excluidos los extremos. Estas cifras delimitan el cálculo y carecen de interpretación clínica.

Las comprobaciones de calidad incluyen exposición, posición, continuidad de los fotogramas, concentración espectral, concordancia entre las dos mitades de la ventana, coincidencia en al menos dos regiones y, si hay datos útiles, oscilaciones del fondo. La tasa media mínima para el pulso es de 12 fotogramas por segundo. Un intervalo superior a 300 ms entre fotogramas reinicia el tramo de señal. La pérdida de encuadre no termina la sesión. La desconexión prolongada de la cámara sí la detiene.

## Selección y seguimiento de una persona

FaceSelection asigna identificadores temporales dentro de una captura. Usa la posición, la velocidad de desplazamiento y el tamaño de los recuadros. La coincidencia geométrica debe ser única en ambos sentidos. El clic en la vista reflejada se vincula al identificador de la trayectoria que se mostró. Un recuadro caducado o ambiguo no cambia la selección. Los identificadores y las coordenadas no se guardan en el historial ni en el CSV.

Si al principio aparecen varias caras, se espera un clic antes de analizar el pulso. Se admite un margen de 0,4 s para que el detector complete el grupo. Si una persona entra con el seguimiento ya establecido y las trayectorias se distinguen, se conserva la ventana del rostro que ya se estaba midiendo. Solo se calcula una serie de pulso y PRV. La estimación respiratoria excluye las zonas que invaden otra cara o sobrepasan la separación estimada entre personas próximas.

Los cruces con solapamiento importante pausan la señal y se pide una nueva selección. En grupo, si se pierde la trayectoria, la app limita la recuperación automática a un intervalo breve y no elige a la única persona que quede por descarte. En una nueva selección se vacían los datos de las ventanas de señal, la PRV y la zona manual del pecho. Si había lecturas en la sesión previa, se inicia otra serie en el historial. Un cambio de sitio instantáneo, una oclusión o un fallo de detección pueden confundir al seguimiento geométrico. No existe reconocimiento de identidad ni se almacenan plantillas faciales.

## Cuándo se acepta una lectura

La app compara la frente y las mejillas. Necesita al menos dos zonas útiles. Si una falla, prueba las combinaciones de dos regiones. El gráfico usa las regiones seleccionadas. La estimación principal parte de 12 segundos y contrasta sus dos mitades.

**En reposo.** Cuando el ruido reduce la correlación global, la app también puede verificar que las oscilaciones de color coinciden en fase a la frecuencia candidata. Con una referencia reciente a 2 ppm o menos, si fallan las mitades, puede contrastar dos tramos de dos tercios de la señal. Se exigen además una separación máxima de 3 ppm entre zonas y poca deriva de fase. Esta excepción nunca renueva la referencia que la permitió. La referencia caduca a los 7,1 s. Una pareja de zonas con poca concentración espectral o un salto aislado en dos zonas puede requerir una segunda estimación compatible. No se repite el valor anterior para rellenar huecos.

**En movimiento.** Si un desplazamiento, cambio de tamaño o giro oscila cerca del pulso, el programa comprueba si puede separar los ritmos. Para permitir la lectura, el movimiento debe ser pequeño y tener un pico definido a una distancia de 2 a 6 ppm del candidato. Al menos dos zonas ópticas deben confirmar la frecuencia con suficiente intensidad relativa y poca deriva de fase. La fase del movimiento debe cambiar respecto a la de cada traza óptica en más de 1,10 radianes entre mitades. Cuando ambas señales coinciden, se retira la lectura aunque exista pulso. La PRV conserva su control de movimiento anterior.

**Cambios de ritmo.** Con una referencia reciente, al menos 15 fotogramas por segundo y menos de 0,10 s de cortes estimados, el programa también estudia los últimos 7 s. Exige mayor concentración espectral, correlación entre zonas y concordancia entre las mitades. La estimación corta puede sustituir a la larga si difieren en al menos 2 ppm o si el tramo largo aún mezcla dos ritmos. Se limita el salto a 32 ppm respecto a la referencia. Los vetos por movimiento, iluminación y falta de regiones válidas impiden el cambio. Los límites son decisiones de diseño experimentales. El CSV conserva el formato anterior.

El seguimiento omite los fotogramas de un reajuste breve. Si Vision deja de encontrar la cara, se oculta la lectura actual de inmediato. Se conserva temporalmente la ventana para recuperar una geometría cercana en como máximo 210 ms desde la última muestra útil. Una nueva selección, la salida prolongada de encuadre o un salto amplio reinician la adquisición. El remuestreo de huecos breves solo afecta al procesamiento interno. El historial conserva únicamente estimaciones aceptadas.

## Variabilidad óptica

El motor conserva 30 s de muestras de color para calcular la PRV. Localiza máximos en la señal filtrada con interpolación parabólica. Calcula la raíz de la media de los cuadrados de las diferencias entre intervalos sucesivos válidos (RMSSD), en milisegundos.

Una interrupción de al menos 115 ms reinicia la ventana de PRV. Se exigen unos 20 fotogramas por segundo de media como mínimo, continuidad temporal, compatibilidad con el pulso reciente, al menos 14 pares de intervalos útiles y concordancia de dos zonas faciales. Los filtros pueden descartar variaciones reales. La cadencia, la compresión y el movimiento alteran la estimación. La PRV puede diferir de la variabilidad calculada con los intervalos RR de un ECG.

## Frecuencia respiratoria por movimiento

La búsqueda respiratoria conserva el encuadre de la ropa durante un gesto breve de la cabeza. Si el desplazamiento relativo supera el umbral durante más de 1,3 s o es muy amplio, se renueva la referencia. Los límites son decisiones de diseño experimentales.

El detector sitúa hasta diez regiones de interés debajo y a los lados del rostro. Busca el cuello de la prenda, la parte alta del pecho y los hombros. El usuario también puede elegir una región bajo la cara en la imagen reflejada. En ese caso se estudian la región y sus dos mitades. La zona manual se mantiene mientras se conserva el seguimiento, salvo que se elija Auto o se cambie de persona.

1. Se toman muestras unas diez veces por segundo. Se promedian bloques de luminancia y se normaliza el contraste local. Entre dos imágenes se ajusta un flujo óptico de dos componentes. Se rechazan regiones planas, cambios bruscos, velocidades elevadas y desplazamientos con demasiado error residual.
2. Una media móvil de 0,7 s sobre la velocidad vertical reduce el ruido. Se conservan hasta 30 s por zona. Los huecos breves se excluyen del ajuste. La estimación se retira si se pierde la cara. Una nueva selección, una interrupción prolongada o un cambio amplio de posición reinician la adquisición. Una señal insuficiente de pulso por sí sola no anula la búsqueda respiratoria.
3. Tras unos 20 s útiles, se analiza el espectro en tiempos reales de captura una vez por segundo. Se elimina la tendencia lineal, se limitan valores atípicos y se comprueba la presencia del ritmo en ambas mitades de la ventana y el movimiento reciente. Se exige un mínimo de 2,45 ciclos. Se aceptan entre 6 y 32 ciclos por minuto. Estos valores son límites del algoritmo.
4. Si hay varias candidatas, se favorece el acuerdo en frecuencia y fase. Una sola región puede producir lectura si su señal es clara. Las estimaciones incompatibles de fuerza parecida dejan la cifra en blanco. La cara y dos zonas del fondo se usan como referencia para descartar desplazamientos globales. La curva azul representa velocidad vertical suavizada y su escala es relativa.

El método estima la frecuencia de un movimiento, sin medir directamente flujo de aire ni volumen respiratorio. Puede confundir movimientos repetidos con respiraciones o perder una pauta irregular. Los controles de fondo dependen de que exista textura visible. Los cambios de ritmo tardan en reflejarse por la longitud de la ventana. No se debe interpretar un hueco como una pausa respiratoria. Los límites y filtros son experimentales.

## Registro local

La ventana mini mantiene la cifra sobre las demás ventanas. La cifra anterior se atenúa al perder la señal y deja de contabilizarse como una lectura actual. Los intervalos sin resultados se muestran sin línea. El cambio compara 11 lecturas consecutivas a lo largo de unos 10 s. El resumen usa todas las estimaciones válidas de la sesión actual, con una ponderación igual por lectura.

Las ventanas de señal están acotadas. El historial de pulso crece en memoria con una fila pequeña por estimación válida hasta vaciarlo o salir. El CSV separa las columnas con punto y coma e incluye sesión, fecha y hora UTC del registro, segundos desde el comienzo, pulso en ppm, frecuencia de muestreo y número de zonas coincidentes. No contiene imágenes, respiración, PRV ni señales RGB. La aplicación está aislada en el entorno de macOS y no solicita acceso al micrófono ni permisos de red.

## Reproducción

Con las herramientas de línea de comandos de Xcode y el SDK de macOS 14 o posterior, ejecuta desde la carpeta que contiene este documento las siguientes órdenes.

```sh
cd Codigo
bash test.sh
bash build.sh
```

La última orden crea la aplicación en la carpeta dist con firma local. Para compilar otra vez, utiliza una carpeta de salida nueva como argumento de build.sh. Se ha preparado para Apple Silicon. No utiliza paquetes externos.

| Prueba | Comprobaciones | Cobertura |
| --- | ---: | --- |
| Señal sintética | 91 | Frecuencias, cadencias de cámara y controles de rechazo |
| Captura | 35 | Simultaneidad de datos, pérdida del rostro, recuperación y memoria |
| Registro | 16 | Gráfica de 60 s, cambio, separación de sesiones, resumen y CSV |
| Estados del monitor | 60 | Plano completo, selección, encuadre del pecho, datos antiguos, duplicados, avisos, parada y borrado |
| Variabilidad | 9 | Modulación, cadencia, huecos, frecuencia incompatible y señal insuficiente |
| Respiración | 51 | Región única, cuello de la camiseta, velocidad variable, ruido, movimiento común y señales ausentes |
| Movimiento | 11 | Traslación, giro, sombra, reflejo, ruido y movimiento periódico |
| Robustez | 39 | Seguimiento, máscaras, pérdidas breves, recuperación y controles entre señales |
| Respuesta | 117 | Cambios de ritmo, rechazo de luz y movimiento, distintas cadencias y ejes |
| Comparación adaptativa | 11 | Señal débil, balanceo, cambios en escalón y rampa, controles negativos |
| Selección de rostro | 32 | Grupos, orden de detección, pérdida, cruces, cambio de persona y zonas de ropa |
| Exposición | 15 | Reflejos, saturación, destellos, canales de color, ruido, movimiento, diagnóstico y fondo |
| Continuidad | 20 | Cortes tras una medición estable, cambios de iluminación, señal débil, recuperación y controles sin señal |
| Iluminación de la máscara | 61 | Ritmos de 44 a 175 ppm, cadencias de 12 a 30 fps, dos métodos de color, señal plana, zonas descartadas y cortes |
| **Total** | **568** | **Pruebas de software** |

### Comparación de los cortes tras la primera lectura

Tests/ContinuityTests.swift proporciona imágenes BGRA y posiciones faciales simuladas. Se programaron tres secuencias por escenario, de 42 s cada una, a 24, 30 y 25 fotogramas por segundo con 64, 83 y 109 ppm, respectivamente. Desde el segundo 18 se comprueba una vez por segundo si hay una estimación nueva. El hueco es el mayor número de comprobaciones consecutivas sin actualización en las tres secuencias. Una pausa menor de un segundo puede no aparecer en esta métrica. Los resultados son pruebas de desarrollo, no medidas de precisión clínica.

| Situación simulada | Hueco máximo en 0.9 | Hueco máximo en 0.10 |
| --- | ---: | ---: |
| Destello de dos fotogramas cada 8 s | 24 s | 0 s |
| Cambio breve de tinte cada 8 s | 4 s | 0 s |
| Cambio de color progresivo de 0,6 s | 4 s | 2 s |
| Señal sustituida por ruido durante 7 s | 12 s | 9 s |
| Tramo plano de 7 s con ruido leve de cámara | 4 s | 6 s |
| Señal persistentemente tenue | 6 s | 6 s |

En la prueba de 7 s con ruido, ambas versiones dieron 44 lecturas a un máximo de 3 ppm del objetivo en 72 ocasiones. La 0.9 emitió otra fuera del margen y la 0.10 ninguna. En el tramo plano, la 0.10 tardó más en dos secuencias. El filtro puede retirar la cifra antes y exigir más confirmación al volver. El cálculo usa ventanas temporales que incluyen el pasado y puede tardar varios segundos en reflejar un cambio. Un hueco más corto por sí solo no demuestra mayor precisión. Faltan pruebas con una webcam real y una referencia simultánea.

### Simulaciones de exposición

La prueba de exposición genera imágenes BGRA de 400 × 240, con fondo oscuro en todos los casos salvo el de oscilación del fondo. La cara se proporciona al detector de prueba. Cada escenario contiene tres repeticiones de 30 s a 30 fps con semillas distintas. Hay 51 ocasiones de lectura en ventanas solapadas. Se cuentan como correctas las lecturas a un máximo de 3 ppm de la frecuencia programada. En los controles sin señal distinguible se cuentan las lecturas emitidas, donde se espera cero. La comparación de la versión anterior se hizo con el mismo generador, antes de añadir las comprobaciones del texto de diagnóstico.

| Escenario | 0.8 | 0.9 |
| --- | ---: | ---: |
| 83 ppm con reflejos parciales, lecturas correctas | 0 | 51 |
| 83 ppm con destellos alternos, lecturas correctas | 0 | 51 |
| 68 ppm con cambio de respuesta de los canales de color, lecturas correctas | 47 | 51 |
| 83 ppm en fondo oscuro con iluminación desigual sin saturación, lecturas correctas | 51 | 51 |
| Modulación solo en rojo, lecturas emitidas | 51 | 0 |
| Saturación total, ruido, oscilación del fondo, balanceo coincidente o ritmos incompatibles, lecturas emitidas en cada caso | 0 | 0 |

Estos ensayos reproducen posibles causas de rechazo. No determinan qué ocurrió en una sesión concreta. Las posiciones son conocidas y la luz se simula numéricamente. Queda pendiente contrastar el resultado con una cámara y una medición de referencia en personas.

La prueba de selección genera dos regiones con pulsos independientes de 72 y 108 ppm. Alterna el orden de las detecciones e introduce una tercera cara durante el seguimiento de la primera. En la prueba se conservaron las 72 ppm y la ventana de PRV. La selección de la segunda región produjo 108 ppm tras volver a reunir señal. Al retirar ese rostro se comprobó que la app dejaba de medir y pedía otra elección. También se ensayó la entrada de una segunda persona tras empezar con una sola. Los recuadros faciales se proporcionaron al programa como datos de prueba. Falta validar la detección y el seguimiento en situaciones reales.

La simulación de 132 segundos utiliza 3.960 fotogramas BGRA a 30 Hz con las posiciones del rostro simuladas. El localizador se invoca 796 veces. El pulso programado pasa de 81 a 102 y posteriormente a 69 ppm. Se simula una pérdida del rostro entre los segundos 97 y 100. Las lecturas de control a los 20, 55, 95 y 130 segundos fueron 81, 102, 69 y 69 ppm. Se comprobó que el pulso vuelve antes que la PRV al recuperar el encuadre. Las pruebas verifican la respuesta del programa a entradas conocidas. La precisión con personas y la detección positiva con el modo alternativo siguen pendientes de validación.

Durante la prueba integrada de 132 s se desplaza únicamente el borde de la camiseta a 16 ciclos por minuto. La app recuperó 16 en búsqueda automática, con la zona elegida y al volver al modo automático. La selección no interrumpió el pulso ni la PRV. La señal respiratoria se retiró al perder el rostro y se recuperó al volver a encuadrarlo.

Las pruebas específicas generan imágenes sintéticas con un solo hombro activo o un borde de tela en movimiento, además de casos sin contraste, ruido aleatorio, cambios de iluminación, oscilación de toda la escena y dos regiones incompatibles. Una prueba independiente dentro de la batería simula un escote curvo y tejido con rayas oblicuas, deriva, luz variable, ruido y cadencia de vídeo irregular. El patrón pasa de unos 13 a 20 ciclos por minuto. Se comprueban los tramos estables antes y después del cambio. Las pruebas no cuantifican la precisión en personas reales.

## Comparación del motor de pulso

Se compiló el mismo generador de Tests/MotionTests.swift con cada motor y se ejecutó con la opción `--adaptive`. La prueba usa imágenes sintéticas y proporciona la posición de la cara con pequeños errores. No evalúa la localización con Vision ni la precisión en personas. Son escenarios de desarrollo y sirvieron para ajustar los parámetros.

Cada fila usa doce secuencias de 34 s a 24 fotogramas por segundo, con diferentes semillas de ruido. Cada secuencia admite 21 lecturas. El total de 252 instantes incluye ventanas solapadas, por lo que las lecturas no son independientes. Se cuenta cada resultado a 3 ppm o menos del objetivo de 81 ppm. Los huecos quedan fuera del recuento. En estas cinco pruebas, las estimaciones emitidas quedaron dentro del margen.

| Aciertos sobre 252 ocasiones | 0.5.1 | 0.6 | 0.7 y 0.8 | 0.9 | 0.10 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Reposo, señal clara | 252 | 252 | 252 | 252 | 252 |
| Señal débil | 221 | 210 | 229 | 235 | 236 |
| Señal muy débil | 68 | 72 | 79 | 97 | 102 |
| Balanceo leve de 84 ciclos por minuto y pulso de 81 ppm | 252 | 0 | 252 | 252 | 252 |
| Desplazamiento lateral | 0 | 252 | 252 | 252 | 252 |

En los controles siguientes es preferible abstenerse. La última fila representa una coincidencia deliberada, con un pulso real simulado. No es un falso positivo.

| Lecturas emitidas sobre 252 ocasiones | 0.5.1 | 0.6 | 0.7 y 0.8 | 0.9 | 0.10 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Balanceo periódico sin pulso | 252 | 0 | 0 | 0 | 0 |
| Ruido sin pulso | 0 | 1 | 0 | 0 | 0 |
| Balanceo exactamente al ritmo del pulso | 252 | 0 | 0 | 0 | 0 |

Al simular una subida de 81 a 99 ppm y una bajada de 81 a 63 ppm a partir del segundo 20, se midió el tiempo hasta la primera estimación a 1 ppm o menos del nuevo valor. En ambos ensayos fue de 9,42 s para las versiones 0.5.1 y 0.6 y de 5,42 s para las versiones 0.7, 0.8, 0.9 y 0.10. En una rampa de 1 ppm por segundo, la última lectura pasó de 93 a 96 ppm frente a un objetivo de unas 99 ppm en ese instante. No se garantiza el mismo retardo en otras condiciones.

En los once escenarios de movimiento originales se conservaron las lecturas de giro, inclinación, traslación, cambio de distancia y reflejos. El control de coincidencia muestra un límite del método. Si la cámara capta señales muy débiles o indistinguibles, el pulso puede quedar en gris aunque la persona esté en el encuadre.

## Referencias

- [Seguimiento y selección adaptativa de zonas faciales ante el movimiento](https://pubmed.ncbi.nlm.nih.gov/37882346/).
- [Influencia de las regiones faciales y las condiciones de captura en la señal óptica](https://www.nature.com/articles/s41746-025-01814-9).

- [Detección automática de la región de interés para monitorización respiratoria](https://pubmed.ncbi.nlm.nih.gov/26640970/).
- [Estimación respiratoria y artefactos de movimiento en vídeo](https://pubmed.ncbi.nlm.nih.gov/36086435/).

- [Principios de la fotopletismografía remota](https://pubmed.ncbi.nlm.nih.gov/28113245/).
- [Revisión de la variabilidad óptica frente a la del ECG](https://pubmed.ncbi.nlm.nih.gov/22809539/).
