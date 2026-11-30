clc; close all;

paramsCalibracion = cameraParams;

% =========================================================================
% 1. CONFIGURACIÓN DE POSTURAS EN TODOS LOS EJES Y ZONA MUERTA EXTERNA
% =========================================================================
zonaMuertaDeg = 1.5; % Filtra ruido residual en reposo

% 8 posturas: Reposo, +X, -X, +Y, -Y y diagonales combinadas (seguro < betaMaxIK = 10)
posturasPrueba = [
     0,  0;   % Foto 1: Reposo (tara inicial 2D)
     5,  0;   % Foto 2: Eje +X
    -5,  0;   % Foto 3: Eje -X
     0,  5;   % Foto 4: Eje +Y
     0, -5;   % Foto 5: Eje -Y
     4,  4;   % Foto 6: Diagonal (+X, +Y)
    -4, -4;   % Foto 7: Diagonal (-X, -Y)
     4, -4    % Foto 8: Diagonal (+X, -Y)
];
numFotos = size(posturasPrueba, 1);

% =========================================================================
% 2. CONEXIÓN CON ARDUINO Y POSICIÓN INICIAL
% =========================================================================
if ~exist('puerto', 'var') || ~isvalid(puerto)
    puerto = serialport("COM16", 115200);
    configureTerminator(puerto, "LF");
    pause(2);
end
moverPlataforma(0, 0, puerto);

% =========================================================================
% 3. INICIALIZACIÓN DE LA CÁMARA EN 1280x720 (OBLIGATORIO PARA undistortImage)
% =========================================================================
listaCamaras = webcamlist;
fprintf('Cámaras disponibles:\n');
for k = 1:length(listaCamaras)
    fprintf('  %d -> %s\n', k, listaCamaras{k});
end

if isempty(listaCamaras)
    error('No se ha detectado ninguna cámara conectada.');
else
    indiceCamara = 1;
end

cam = webcam(indiceCamara);

if any(strcmp(cam.AvailableResolutions, '1280x720'))
    cam.Resolution = '1280x720';
else
    warning('La cámara no lista 1280x720; se usará la resolución por defecto (%s).', cam.Resolution);
end

figLive = figure('Name', 'Vista en Vivo Corregida (undistortImage)', 'Color', 'w', 'NumberTitle', 'off');
axLive  = axes('Parent', figLive);

imgInicial = undistortImage(snapshot(cam), paramsCalibracion);
[alto, ancho, ~] = size(imgInicial);
hImg = imshow(imgInicial, 'Parent', axLive);
hold(axLive, 'on');
plot(axLive, ancho/2, alto/2, '+w', 'MarkerSize', 16, 'LineWidth', 1.2);
hold(axLive, 'off');

% Configurar disparo manual por tecla sobre la ventana de vídeo
setappdata(figLive, 'capturar', false);
set(figLive, 'KeyPressFcn', @(src, ~) setappdata(src, 'capturar', true));

% =========================================================================
% 4. BUCLE DE MOVIMIENTO EN TODOS LOS EJES + ESPERA DE BOTÓN PARA CAPTURAR
% =========================================================================
imgs           = cell(1, numFotos);
angGiro        = nan(1, numFotos);
angIncCruda    = nan(1, numFotos);
angIncAjustada = nan(1, numFotos);
sentIncCrudo   = nan(1, numFotos);
sentIncAjust   = nan(1, numFotos);
infos          = cell(1, numFotos);
taraInc        = [0, 0];

fprintf('\n--- PRUEBA EN TODOS LOS EJES (%d CAPTURAS) ---\n', numFotos);
fprintf('En cada paso los servos se moverán al eje indicado.\n');
fprintf('Gira la base en Z si quieres y pulsa CUALQUIER TECLA en la ventana de vídeo para sacar la foto.\n\n');

try
    for i = 1:numFotos
        betaX = posturasPrueba(i, 1);
        betaY = posturasPrueba(i, 2);

        % 1) Mover servos a la postura correspondiente
        moverPlataforma(betaX, betaY, puerto);

        % 2) Mostrar cámara en vivo y esperar hasta que pulses una tecla
        setappdata(figLive, 'capturar', false);
        figure(figLive); % Asegurar foco de teclado en la ventana de vídeo

        while isgraphics(figLive) && ~getappdata(figLive, 'capturar')
            frameLive = undistortImage(snapshot(cam), paramsCalibracion);
            set(hImg, 'CData', frameLive);
            title(axLive, sprintf('EN VIVO [%d/%d] Servos: [betaX=%+.1f°, betaY=%+.1f°] — Pulsa CUALQUIER TECLA para capturar', ...
                i, numFotos, betaX, betaY), 'FontSize', 10.5, 'Color', [0 0.45 0.75]);
            drawnow;
        end

        if ~isgraphics(figLive)
            moverPlataforma(0, 0, puerto);
            clear cam;
            error('Ventana cerrada antes de completar las %d capturas.', numFotos);
        end

        % 3) Capturar fotograma definitivo, corregir distorsión y analizar
        imgCruda     = snapshot(cam);
        imgCapturada = undistortImage(imgCruda, paramsCalibracion);
        imgs{i}      = imgCapturada;

        [~, ~, ~, ~, ~, ~, ~, ~, infoBase] = detectarBolas(imgCapturada);
        [angGiro(i), angIncCruda(i), sentIncCrudo(i), infos{i}] = calcularAnguloBase(imgCapturada, infoBase);

        % 4) Guardar tara vectorial en la Foto 1 [0, 0] y ajustar externamente
        if i == 1 && ~isnan(angIncCruda(i))
            taraInc = [angIncCruda(i) * cosd(2 * sentIncCrudo(i)), ...
                       angIncCruda(i) * sind(2 * sentIncCrudo(i))];
        end
        [angIncAjustada(i), sentIncAjust(i)] = ajustarInclinacion2D(angIncCruda(i), sentIncCrudo(i), taraInc, zonaMuertaDeg);

        set(hImg, 'CData', imgCapturada);
        title(axLive, sprintf('¡Foto %d/%d CAPTURADA! [betaX=%+.1f°, betaY=%+.1f°]', ...
            i, numFotos, betaX, betaY), 'FontSize', 11, 'Color', [0 0.65 0.2]);
        drawnow;
        pause(0.25);

        if infos{i}.baseDetectada
            fprintf('  -> Foto %d (Cmd: [%+5.1f°, %+5.1f°]) | Giro: %6.2f° | Inc. Cruda: %5.2f° -> Ajustada: %5.2f° | Sentido: %5.1f°\n', ...
                i, betaX, betaY, angGiro(i), angIncCruda(i), angIncAjustada(i), sentIncAjust(i));
        else
            fprintf('  -> Foto %d (Cmd: [%+5.1f°, %+5.1f°]): No se detectó la plataforma azul.\n', i, betaX, betaY);
        end
    end

    moverPlataforma(0, 0, puerto);

catch ME
    try, moverPlataforma(0, 0, puerto); catch, end
    if isgraphics(figLive), close(figLive); end
    clear cam;
    rethrow(ME);
end

if isgraphics(figLive)
    close(figLive);
end
clear cam;

% =========================================================================
% 5. TABLA COMPARATIVA: COMANDO SERVOS vs. MEDICIÓN CÁMARA
% =========================================================================
fprintf('\n============================== RESUMEN DE PRUEBA ==============================\n');
fprintf('%-6s | %-15s | %-9s | %-9s | %-10s | %-11s | %-15s\n', ...
    'Foto', 'Cmd [bX, bY]', 'Inc. Cmd', 'Giro (°)', 'Inc. Cruda', 'Inc. Ajust.', 'Sentido Ajust.');
fprintf('---------------------------------------------------------------------------------\n');
for i = 1:numFotos
    bX = posturasPrueba(i, 1);
    bY = posturasPrueba(i, 2);
    incCmd = hypot(bX, bY);
    if infos{i}.baseDetectada
        strSent = sprintf('%.1f / %.1f', sentIncAjust(i), mod(sentIncAjust(i) + 180, 360));
        fprintf('Foto %-1d | [%+5.1f, %+5.1f] | %7.2f° | %7.2f° | %8.2f° | %9.2f° | %-15s\n', ...
            i, bX, bY, incCmd, angGiro(i), angIncCruda(i), angIncAjustada(i), strSent);
    else
        fprintf('Foto %-1d | [%+5.1f, %+5.1f] | %7.2f° | %-9s | %-10s | %-11s | %-15s\n', ...
            i, bX, bY, incCmd, 'NaN', 'NaN', 'NaN', 'Sin base');
    end
end
fprintf('=================================================================================\n');

% =========================================================================
% 6. VISUALIZACIÓN COMPARATIVA FINAL (CUADRÍCULA 2x4 DE LAS 8 CAPTURAS)
% =========================================================================
figure('Name', 'Resultados en Todos los Ejes (8 Capturas)', 'Color', 'w', 'Position', [30, 50, 1520, 760]);
for i = 1:numFotos
    ax = subplot(2, 4, i);
    dibujarResultadoCaptura(ax, imgs{i}, posturasPrueba(i, :), angGiro(i), angIncCruda(i), angIncAjustada(i), sentIncAjust(i), infos{i}, i);
end

figure('Name', 'Máscaras HSV del Anillo (8 Capturas)', 'Color', 'w', 'Position', [60, 80, 1520, 760]);
for i = 1:numFotos
    ax = subplot(2, 4, i);
    dibujarMascaraCaptura(ax, imgs{i}, infos{i}, sentIncCrudo(i), i);
end

% ================= FUNCIONES AUXILIARES DEL SCRIPT / CONTROL =================

function [angAjustado, sentAjustado] = ajustarInclinacion2D(angCrudo, sentCrudo, taraVec, zonaMuerta)
    if isnan(angCrudo) || isnan(sentCrudo)
        angAjustado  = NaN;
        sentAjustado = NaN;
        return;
    end
    vecMedido = [angCrudo * cosd(2 * sentCrudo), angCrudo * sind(2 * sentCrudo)];
    vecCorr   = vecMedido - taraVec;

    angAjustado  = hypot(vecCorr(1), vecCorr(2));
    sentAjustado = mod(0.5 * atan2d(vecCorr(2), vecCorr(1)), 180);

    if angAjustado < zonaMuerta
        angAjustado = 0;
    end
end

function dibujarResultadoCaptura(ax, img, cmdBeta, anguloGiro, angCruda, angAjustada, sentidoInclinacion, info, idx)
    imshow(img, 'Parent', ax); hold(ax, 'on');

    if ~info.baseDetectada
        title(ax, sprintf('F%d [%+.0f°, %+.0f°] Sin base', idx, cmdBeta(1), cmdBeta(2)), 'Color', 'r', 'FontSize', 9);
        hold(ax, 'off');
        return;
    end

    cx  = info.centroBase(1);
    cy  = info.centroBase(2);
    a   = info.semiejeMayor;
    b   = info.semiejeMenor;
    phi = info.orientacionMayor;
    dirInc = sentidoInclinacion;

    t = linspace(0, 2*pi, 200);
    xElipse = cx + a*cos(t)*cosd(phi) - b*sin(t)*sind(phi);
    yElipse = cy - a*cos(t)*sind(phi) - b*sin(t)*cosd(phi);
    plot(ax, xElipse, yElipse, '-w', 'LineWidth', 1.2);
    plot(ax, cx + info.radioPegatinaPx * cos(t), cy - info.radioPegatinaPx * sin(t), ':y', 'LineWidth', 0.9);

    plot(ax, [cx - a*cosd(phi), cx + a*cosd(phi)], ...
             [cy + a*sind(phi), cy - a*sind(phi)], '--w', 'LineWidth', 0.9);
    quiver(ax, cx, cy,  b*cosd(dirInc), -b*sind(dirInc), 0, 'Color', [1 0.2 0.8], 'LineWidth', 1.8, 'MaxHeadSize', 0.25);
    quiver(ax, cx, cy, -b*cosd(dirInc),  b*sind(dirInc), 0, 'Color', [1 0.2 0.8], 'LineWidth', 1.8, 'MaxHeadSize', 0.25);

    longEje = info.radioPegatinaPx * 1.1;
    quiver(ax, cx, cy, longEje, 0, 0, 'Color', [1 0.85 0.2], 'LineWidth', 1.2, 'MaxHeadSize', 0.15);
    quiver(ax, cx, cy, 0, -longEje, 0, 'Color', [1 0.85 0.2], 'LineWidth', 1.2, 'MaxHeadSize', 0.15);

    plot(ax, cx, cy, 'wo', 'MarkerFaceColor', 'w', 'MarkerSize', 5);

    if info.naranja.detectado
        dibujarMarcadorCompacto(ax, cx, cy, info.naranja, 'X', [1 0.5 0], [0 1 1], [-95, -45]);
    end
    if info.verde.detectado
        dibujarMarcadorCompacto(ax, cx, cy, info.verde, 'Y', [0.2 1 0.2], [0.4 1 0.4], [14, -15]);
    end

    title(ax, sprintf('F%d [%+.0f°,%+.0f°] | Giro: %.1f°\nInc: %.1f° (Cruda: %.1f°) | Dir: %.0f°', ...
        idx, cmdBeta(1), cmdBeta(2), anguloGiro, angAjustada, angCruda, sentidoInclinacion), 'FontSize', 8.5);
    hold(ax, 'off');
end

function dibujarMarcadorCompacto(ax, cx, cy, m, nombre, colorCuad, colorReal, offsetTexto)
    plot(ax, m.rectangulo(:, 1), m.rectangulo(:, 2), '-', 'Color', colorCuad, 'LineWidth', 1.4);
    plot(ax, [cx, m.centroCuadrado(1)], [cy, m.centroCuadrado(2)], '--', 'Color', colorCuad, 'LineWidth', 0.9);
    plot(ax, [m.centroCuadrado(1), m.centroReal(1)], [m.centroCuadrado(2), m.centroReal(2)], '-y', 'LineWidth', 1.2);
    plot(ax, [cx, m.centroReal(1)], [cy, m.centroReal(2)], '-', 'Color', colorReal, 'LineWidth', 1.8);
    plot(ax, m.centroReal(1), m.centroReal(2), 'o', 'Color', colorReal, 'MarkerFaceColor', colorReal, 'MarkerSize', 5);

    etiqueta = sprintf('%s: %.1f°', nombre, m.anguloReal);
    text(ax, m.centroReal(1) + offsetTexto(1), m.centroReal(2) + offsetTexto(2), etiqueta, ...
        'Color', 'w', 'BackgroundColor', [0.1 0.1 0.1], 'EdgeColor', colorReal, ...
        'FontSize', 7.5, 'FontWeight', 'bold', 'Margin', 1.5);
end

function dibujarMascaraCaptura(ax, img, info, dirInc, idx)
    [alto, ancho, ~] = size(img);
    vista = uint8(zeros(alto, ancho, 3));
    vista(:, :, 1) = uint8(info.mascaraNaranja) * 255;
    vista(:, :, 2) = uint8(info.mascaraNaranja) * 120 + uint8(info.mascaraVerde) * 255;

    imshow(vista, 'Parent', ax); hold(ax, 'on');
    if info.baseDetectada
        cx = info.centroBase(1); cy = info.centroBase(2);
        a = info.semiejeMayor; b = info.semiejeMenor; phi = info.orientacionMayor;
        t = linspace(0, 2*pi, 200);
        plot(ax, cx + a*cos(t)*cosd(phi) - b*sin(t)*sind(phi), ...
                 cy - a*cos(t)*sind(phi) - b*sin(t)*cosd(phi), '-w', 'LineWidth', 1);
        plot(ax, [cx - b*cosd(dirInc), cx + b*cosd(dirInc)], ...
                 [cy + b*sind(dirInc), cy - b*sind(dirInc)], '-m', 'LineWidth', 1.5);
    end
    title(ax, sprintf('Máscara F%d', idx), 'FontSize', 9);
    hold(ax, 'off');
end