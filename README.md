<a id="readme-top"></a>

<div align="center">

<img src="docs/demo_trayectoria_circular.gif" alt="Demostración en vivo: seguimiento de trayectoria circular en la plataforma Ball-on-Plate" width="520">

<br><br>

<h1>Ball-on-Plate Balancing System (Visión Artificial + LQI Predictivo y Kalman)</h1>

***Sistema mecatrónico de equilibrado bola-plato de 2 GDL en tiempo real con visión artificial en espacio HSV, autocalibración de orientación por marcadores, cinemática inversa analítica y control óptimo LQI con Filtro de Kalman y predictor de retardo.***

**[🎬 Ver vídeo de equilibrado en tiempo real →](Videos/videoPrueba.mp4)** · **[🌀 Ver vídeo de trayectoria circular →](Videos/VideoTrayectoriaCircular.mp4)**<br>
<sub>Implementado en MATLAB y Arduino UNO R3 a 30 FPS con registro automático de telemetría en CSV y modos interactivos de control.</sub>

<br>

[![MATLAB](https://img.shields.io/badge/MATLAB-Control_%26_CV-0076A8?style=flat-square)](https://www.mathworks.com/products/matlab.html)
[![Arduino](https://img.shields.io/badge/Arduino-UNO_R3-00979D?style=flat-square&logo=arduino&logoColor=white)](https://www.arduino.cc/)
[![Control LQI](https://img.shields.io/badge/Control-LQI_%2B_Kalman-6A1B9A?style=flat-square)](#control-lqi)
[![Computer Vision](https://img.shields.io/badge/Vision-HSV_%2B_Morfolog%C3%ADa-2E7D32?style=flat-square)](#vision-artificial)
[![2 GDL](https://img.shields.io/badge/Cinem%C3%A1tica-2_GDL_IK-E65100?style=flat-square)](#cinematica-inversa)
[![30 FPS](https://img.shields.io/badge/Lazo_Cerrado-30_FPS_(115200_bps)-D95319?style=flat-square)](#arquitectura)

<br>

[Resumen](#resumen) ·
[Demo](#demo) ·
[Arquitectura y Hardware](#arquitectura) ·
[Visión Artificial](#vision-artificial) ·
[Cinemática Inversa](#cinematica-inversa) ·
[Control LQI y Kalman](#control-lqi) ·
[Modos Interactivos](#modos-interactivos) ·
[Ensayos y Datos](#ensayos) ·
[Estructura](#estructura) ·
[Ejecución](#ejecucion) ·
[Autores](#autores)

</div>

---

<a id="resumen"></a>
## Acerca del Proyecto y Resumen

Este repositorio implementa un **sistema completo de equilibrado bola-plato (*Ball-on-Plate*) de 2 grados de libertad**, capaz de estabilizar una esfera metálica en el centro de una plataforma circular, desplazarla hacia cualquier punto seleccionado con el ratón o hacerla seguir una **trayectoria circular continua**, todo ello en tiempo real a partir de una cámara cenital.

A diferencia de los enfoques clásicos sensibles a la orientación de la cámara o al retardo de la tubería de visión, el sistema integra cinco componentes clave:

- **Visión artificial robusta en HSV (`detectarBolas.m`):** detección automática de la plataforma azul ($R = 75\,\text{mm}$), cálculo dinámico de la escala `mmPorPixel` y segmentación morfológica de la bola con filtrado geométrico (área relativa, circularidad, relación de aspecto y continuidad espacial entre fotogramas).
- **Invarianza a la rotación (`calcularAnguloBase.m` + `rotarError.m`):** detección en tiempo real de marcadores de color perimetrales (naranja para $+X$ y verde para $+Y$) para medir el giro físico de la base y proyectar las consignas de inclinación al marco real de los servomotores.
- **Cinemática inversa analítica 2 GDL (`cinematicaInversa.m`):** resolución exacta del mecanismo biela-manivela de ambos servos en milímetros con compensación de posición neutra (`aplicarReposo.m`) y protecciones de rango seguro.
- **Control óptimo LQI + Filtro de Kalman + Predictor de retardo (`control_LQI_Kalman.m`):** estimación de estado $[p, v]^T$ con paso adaptativo $dt$, predicción adelantada de **4 pasos** ($\approx 133\,\text{ms}$) para compensar latencias de cámara/serie/servos, freno de captura suave y acción integral con *anti-windup*.
- **Actuación de alta resolución en Arduino (`Main/Main.ino`):** comunicación serie a `115200 bps` enviando consignas decimales convertidas directamente a microsegundos PWM (`544–2400 µs`).

---

<a id="demo"></a>
## Demostración en Funcionamiento

A continuación se muestran dos vistas del sistema real operando en lazo cerrado a `30 FPS`: la puesta en marcha del banco experimental completo y el seguimiento visual cenital de la esfera (arriba en la cabecera puede verse en primer plano una órbita circular completa de $360^\circ$ con periodo $T = 6.5\,\text{s}$):

<table>
  <tr>
    <td width="50%" align="center"><img src="docs/demo_montaje_en_marcha.gif" alt="Banco de pruebas completo en funcionamiento" width="100%"></td>
    <td width="50%" align="center"><img src="ImgMascaras/MascarasBola/12-Resultado%20final.png" alt="Detección cenital de la plataforma y la esfera" width="100%"></td>
  </tr>
  <tr>
    <td align="center"><sub>Banco de pruebas completo en operación (MATLAB, fuente conmutada, Arduino UNO y plataforma 2 GDL).</sub></td>
    <td align="center"><sub>Seguimiento cenital en tiempo real: centroide de la placa (rojo) y posición de la bola (verde).</sub></td>
  </tr>
</table>

---

<a id="arquitectura"></a>
## Arquitectura del Sistema y Hardware

El lazo cerrado se divide en una **estación de cómputo en MATLAB** (adquisición a `640 × 480 px` y `30 FPS`, visión artificial, estimación Kalman, control LQI y cinemática inversa) y un **controlador embebido en Arduino UNO R3** encargado de la generación sincronizada de pulsos PWM hacia los dos servomotores:

| Componente | Especificación | Función en el sistema |
| :--- | :--- | :--- |
| **Microcontrolador** | Elegoo / Arduino UNO R3 (`COM3`, `115200 bps`) | Recibe `q1,q2\n` por puerto serie y actualiza ambos servos en la misma iteración mediante `writeMicroseconds()`. |
| **Actuadores** | 2 servomotores DM996 en pines `D9` y `D10` (`544–2400 µs`) | Inclinan la plataforma en $\beta_x$ y $\beta_y$ a través del mecanismo biela-manivela ($r = 22.1\,\text{mm}$, $L = 50.2\,\text{mm}$). |
| **Alimentación** | Fuente conmutada externa dedicada | Suministra corriente estable a los servomotores evitando caídas de tensión o reinicios del Arduino. |
| **Plataforma** | Disco circular azul ($R = 75\,\text{mm}$) + marcadores | Superficie de rodadura de alto contraste con pegatinas naranja ($+X$) y verde ($+Y$) situadas a $80\,\text{mm}$ del centro. |
| **Sensor óptico** | Cámara cenital (`640 × 480`, `30 FPS`, `dt = 33.4 ms`) | Captura el plano completo de la plataforma y permite calibración intrínseca (`cameraCalibrate.m`). |

<table>
  <tr>
    <td width="50%"><img src="test/arduino.jpeg" alt="Microcontrolador Elegoo UNO R3"></td>
    <td width="50%"><img src="test/fuente.jpeg" alt="Fuente de alimentación conmutada externa"></td>
  </tr>
  <tr>
    <td align="center"><sub>Microcontrolador Elegoo UNO R3 (pines PWM D9 y D10).</sub></td>
    <td align="center"><sub>Fuente de alimentación dedicada para los servomotores.</sub></td>
  </tr>
</table>

---

<a id="vision-artificial"></a>
## Visión Artificial y Detección de Orientación

### 1. Segmentación de la plataforma y la bola (`detectarBolas.m`)

Para mantener los `30 FPS` en tiempo real, cada fotograma se submuestrea con `paso = 3` y se procesa en espacio **HSV**:

1. **Detección de la base azul:** umbralización en $H \in [0.55, 0.75]$, $S \ge 0.62$, $V \ge 0.15$, cierre morfológico (`imclose`), extracción de la componente conectada mayor (`bwareafilt`) y envolvente convexa (`bwconvhull`) para estimar centroide, radio en píxeles y escala `mmPorPixel = 75 / radioBase`.
2. **Detección de la bola dentro de la ROI:** erosión de la envolvente (`imerode`), búsqueda de regiones no azules o con componente roja $R > 0.22$, limpieza morfológica (`imclose` → `imfill` → `imopen` → `bwareaopen`) y filtrado multicriterio:
   - Área relativa $\in [0.0040,\; 0.0650]$ del área de la placa.
   - Circularidad $\ge 0.70$, relación de aspecto $\ge 0.76$ y extensión $\in [0.55,\; 0.92]$.
   - Radio útil $\le 0.95\,R$ y salto máximo entre frames consecutivos $\le 32\,\text{mm}$.

### 2. Cálculo automático del ángulo de la base (`calcularAnguloBase.m`)

Sobre una **máscara anular** entre $6.5\,\text{cm}$ y $9.5\,\text{cm}$ del centro de la plataforma se segmentan en HSV las pegatinas **naranja** (eje $+X$) y **verde** (eje $+Y$). El ángulo detectado permite rotar los comandos de control (`rotarError.m`) para que el equilibrado funcione incluso si la cámara o la base se giran durante la operación.

<table>
  <tr>
    <td width="50%"><img src="ImgMascaras/MascarasBola/MascaraFinalCompleta.png" alt="Imagen original frente a máscara candidata final de la bola"></td>
    <td width="50%"><img src="ImgMascaras/MascarasEjes/12-Resultado%20final%20-%20Angulo%20de%20giro.png" alt="Detección del ángulo de giro mediante marcador naranja"></td>
  </tr>
  <tr>
    <td align="center"><sub>Segmentación de la esfera: imagen original y máscara binaria candidata final.</sub></td>
    <td align="center"><sub>Estimación del ángulo de giro de la plataforma mediante marcadores perimetrales.</sub></td>
  </tr>
</table>

---

<a id="cinematica-inversa"></a>
## Cinemática Inversa 2 GDL

El archivo [`cinematicaInversa.m`](cinematicaInversa.m) resuelve de forma analítica los ángulos $(q_1, q_2)$ de los dos servomotores a partir de las pendientes deseadas $(\beta_x, \beta_y)$ de la plataforma mediante la rotación espacial $R = R_y(\beta_x)\,R_x(\beta_y)$:

| Parámetro geométrico | Valor [mm] | Descripción |
| :--- | :---: | :--- |
| $P_{1,0}$ / $P_{2,0}$ | `[0, 80.0, 10.5]` / `[80.0, 0, 10.5]` | Puntos de enganche superiores bajo la plataforma |
| $S_1$ / $S_2$ | `[0, 55.8, -40.4]` / `[55.8, 0, -40.4]` | Posición de los ejes de giro de ambos servomotores |
| $r$ / $L$ | `22.1` / `50.2` | Longitud del brazo del servo ($r$) y de la biela ($L$) |
| $q_{\text{neutro}}$ | `90°` | Posición horizontal de referencia (ajustada por `aplicarReposo.m`) |
| $\beta_{\max,\text{IK}}$ / $\beta_{\max,\text{ctrl}}$ | `±15.0°` / `±7.5°` | Límite mecánico de seguridad en IK y saturación del controlador |

En cada iteración se selecciona la rama geométrica más cercana al ángulo neutro $\theta_0$ y se valida que $q_1, q_2 \in [0^\circ, 180^\circ]$ antes de transmitir la trama serie (`enviarServos.m`).

---

<a id="control-lqi"></a>
## Control Óptimo LQI, Filtro de Kalman y Predictor de Retardo

El controlador principal ([`control_LQI_Kalman.m`](control_LQI_Kalman.m)) modela cada eje desacoplado de la bola sobre el plato como un sistema de segundo orden con amortiguamiento viscoso ($c = 0.35\,\text{s}^{-1}$) y ganancia de aceleración ($k_u = 180.0\,\text{mm/(s}^2\cdot{}^\circ\text{)}$):

$$\dot{x} = \begin{bmatrix} 0 & 1 \\ 0 & -0.35 \end{bmatrix} x + \begin{bmatrix} 0 \\ 180.0 \end{bmatrix} u, \qquad y = \begin{bmatrix} 1 & 0 \end{bmatrix} x$$

El sistema se discretiza exactamente mediante matriz exponencial (`expm`) a $dt_{\text{nom}} = 0.0334\,\text{s}$ y se aumenta con el estado integral del error de posición:

| Bloque de control | Parámetros configurados | Propósito |
| :--- | :--- | :--- |
| **Regulador LQI** (`dlqr` / Riccati) | $Q_{\text{LQI}} = \operatorname{diag}(0.320,\; 0.220,\; 0.045)$, $R_{\text{LQI}} = 150.0$ | Equilibra rapidez de respuesta, amortiguamiento y suavidad de los servos sin necesidad de *Control System Toolbox* (incluye solver Riccati propio). |
| **Filtro de Kalman adaptativo** | $Q_{\text{kal}} = \operatorname{diag}(0.05,\; 260.0)\cdot\frac{dt}{dt_{\text{nom}}}$, $R_{\text{kal}} = 0.35^2$ | Estima posición y velocidad limpias a partir de medidas discretas en píxeles; mantiene predicción ciega hasta `0.5 s` si hay desenfoque o pérdida puntual. |
| **Predictor de retardo** | `nPred = 4` pasos ($\approx 133\,\text{ms}$) con buffer `betaHistX/Y` | Adelanta el estado estimado descontando las consignas ya enviadas y aún en tránsito por cámara, serie y servos. |
| **Integrador y zona de reposo** | Activo en $d \in (2.0,\; 70.0)\,\text{mm}$, $\|v\| < 90\,\text{mm/s}$, `intMax = 180` | Elimina el error estacionario por desnivel residual sin *windup*; aplica freno derivativo $\times 1.45$ en $d < 15\,\text{mm}$ y zona tranquila en $d < 3.5\,\text{mm}$, $v < 7\,\text{mm/s}$. |

---

<a id="modos-interactivos"></a>
## Modos Interactivos en Tiempo Real

Durante la ejecución de `control_LQI_Kalman.m`, la ventana de vídeo en directo permite cambiar el comportamiento del sistema sin detener el lazo:

| Entrada | Acción |
| :--- | :--- |
| **Click izquierdo sobre la placa** | Fija un nuevo punto de equilibrio $(x_{\text{ref}}, y_{\text{ref}})$ limitado automáticamente a un radio seguro de **`60 mm`**. |
| **Tecla `ESPACIO`** | Detiene cualquier trayectoria activa y devuelve la referencia al centro de la plataforma `(0, 0) mm`. |
| **Tecla `C`** | Activa o desactiva el modo **trayectoria circular** con periodo **`T = 6.5 s`** utilizando el radio del punto objetivo actual ($r > 2\,\text{mm}$). |

---

<a id="ensayos"></a>
## Campaña de Ensayos Experimentales y Análisis

Todos los experimentos quedan registrados automáticamente en formato CSV mediante `registros/registroControlPD.m` y pueden visualizarse y analizarse con [`PlotResults.m`](PlotResults.m) (evolución de posición, velocidad, error, consignas $\beta_x/\beta_y$ y frecuencia real de muestreo en FPS).

La carpeta [`registros/`](registros/) incluye la batería completa de pruebas de validación:

- **Estabilidad y respuesta a escalón:** `1_regimen_permanente_centro.csv`, `2_escalon_eje_x.csv`, `3_escalon_eje_y.csv`, `4_escalon_diagonal.csv`, `6_cambio_referencia.csv`.
- **Rechazo de perturbaciones:** `5_perturbacion_en_centro.csv`.
- **Robustez geométrica y de orientación:** `8.1_rotacion.csv`, `8.2_inclinacion_eje_x.csv`, `8.3_inclinacion_libre.csv`.
- **Robustez frente a iluminación:** `9.1_sombra_ligera.csv`, `9.2_sombra_fuerte.csv`.

---

<a id="estructura"></a>
## Estructura del Repositorio

```text
Ball-PID-CVbalancing/
├── README.md                              # Documentación principal del proyecto
├── control_LQI_Kalman.m                   # Script principal: visión + Kalman + predictor + LQI + GUI interactiva
├── detectarBolas.m                        # Segmentación HSV de la plataforma azul y detección de la esfera
├── calcularAnguloBase.m                   # Detección de marcadores naranja/verde y cálculo del giro de la base
├── rotarError.m                           # Rotación del vector de control según la orientación de la plataforma
├── cinematicaInversa.m                    # Cinemática inversa analítica 2 GDL (biela-manivela)
├── moverPlataforma.m                      # Orquestador de reposo, límites seguros IK y envío a servos
├── aplicarReposo.m                        # Compensación de offset horizontal de reposo
├── enviarServos.m                         # Envío por puerto serie de consignas (q1, q2) al Arduino
├── cameraCalibrate.m                      # Calibración intrínseca de cámara con patrón checkerboard
├── diagnosticoVelocidad.m                 # Diagnóstico de latencia y tasa de fotogramas
├── PlotResults.m                          # Análisis gráfico y post-procesado de registros CSV
├── Main/
│   └── Main.ino                           # Firmware Arduino UNO R3 (115200 bps, PWM en microsegundos D9/D10)
├── registros/                             # Logs CSV de la campaña de pruebas y logger registroControlPD.m
├── ImgMascaras/
│   ├── MascarasBola/                      # Secuencia paso a paso (1..12) del pipeline de detección de la bola
│   └── MascarasEjes/                      # Secuencia paso a paso (1..12) de detección de marcadores y giro
├── docs/
│   ├── demo_trayectoria_circular.gif      # GIF optimizado: órbita circular 360° en primer plano
│   └── demo_montaje_en_marcha.gif         # GIF optimizado: banco de pruebas completo en ejecución
├── Videos/
│   ├── videoPrueba.mp4                    # Demostración de equilibrado en tiempo real
│   └── VideoTrayectoriaCircular.mp4       # Demostración de seguimiento de trayectoria circular
├── ImagesCarlos/ · imagesFer/ · imagesGerman/ · imagesLuis/  # Imágenes de calibración de cámara del equipo
└── test/                                  # Scripts de prueba (calibración cero, ruido, límites, FPS, simulación) y fotos hardware
```

---

<a id="ejecucion"></a>
## Requisitos y Cómo Ejecutar

### Requisitos

- **MATLAB** (con *Image Processing Toolbox* y soporte para `webcam` / *MATLAB Support Package for USB Webcams*; *Control System Toolbox* es opcional gracias al solver Riccati integrado).
- **Arduino IDE** para cargar el firmware [`Main/Main.ino`](Main/Main.ino) en la placa Arduino UNO R3.
- Cámara cenital configurada a `640 × 480` (p. ej. webcam USB o Iriun Webcam) y fuente externa para los dos servomotores.

### Pasos de puesta en marcha

1. **Cargar el firmware en Arduino:** abre `Main/Main.ino` en Arduino IDE, selecciona la placa **Arduino UNO** y el puerto serie correspondiente, y sube el programa. La plataforma se colocará automáticamente en posición horizontal neutra (`90°, 90°`) y emitirá `READY`.
2. **Configurar cámara y puerto en MATLAB:** abre `control_LQI_Kalman.m` y ajusta `indiceCamara` y el puerto serie (`COM3` por defecto) si es necesario.
3. **Ejecutar el lazo de control:**
   ```matlab
   control_LQI_Kalman
   ```
4. **Analizar los resultados registrados:** al cerrar la ventana se guarda automáticamente el CSV en `registros/`. Ejecuta:
   ```matlab
   PlotResults
   ```

---

<a id="autores"></a>
## Autores

Proyecto desarrollado de forma colaborativa por:

- **Germán R. V.** ([@germanrv20](https://github.com/germanrv20))
- **Fernando Martín** ([@FernandoMartin02](https://github.com/FernandoMartin02))
- **Diego Rodríguez González** ([@DiegoRodriguezGonzalez](https://github.com/DiegoRodriguezGonzalez))
- **Luis Marco** ([@luismarco67](https://github.com/luismarco67))
- **Carlos** ([@Carlosdlb](https://github.com/Carlosdlb))

<p align="right"><a href="#readme-top">↑ Volver arriba</a></p>
