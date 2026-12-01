%% =========================================================
%% ANALISIS DEL CONTROLADOR PD - EJES X/Y Y GENERALES
%% =========================================================
clear; clc; close all;

%% 1. SELECCIONAR Y LEER EL ARCHIVO CSV
carpetaRegistros = 'registros';
if ~exist(carpetaRegistros, 'dir')
    carpetaRegistros = pwd;
end

[archivo, ruta] = uigetfile(fullfile(carpetaRegistros, '*.csv'), ...
    'Selecciona el archivo CSV del control PD');
if isequal(archivo, 0)
    disp('Operacion cancelada.');
    return;
end

opts = detectImportOptions(fullfile(ruta, archivo));
datos = readtable(fullfile(ruta, archivo), opts);
columnas = datos.Properties.VariableNames;

%% 2. PROCESAMIENTO DEL TIEMPO, dt Y FPS
tRaw = datos.Tiempo_s - datos.Tiempo_s(1);
if max(tRaw) > 1e4
    t = tRaw * 1e-6;
else
    t = tRaw;
end

% Paso de tiempo entre muestras (dt) y FPS instantaneos
if ismember('dt_s', columnas)
    dt = datos.dt_s;
else
    dt = [NaN; diff(t)];
end

% Evitar divisiones por cero en calculo de FPS
dtValid = dt;
dtValid(dtValid <= 0) = NaN;
fps = 1 ./ dtValid;

%% 3. EXTRACCION DE VARIABLES EXISTENTES (POSICION, VELOCIDAD, SERVOS)
posX  = datos.X_mm;
posY  = datos.Y_mm;
velX  = datos.Vx_mm_s;
velY  = datos.Vy_mm_s;
betaX = datos.BetaX_deg;
betaY = datos.BetaY_deg;

%% 4. EXTRACCION CONDICIONAL DE REFERENCIA, ERROR Y DETECCIONES
% --- REFERENCIA ---
if ismember('RefX_mm', columnas)
    refX = datos.RefX_mm;
    tieneRefX = true;
elseif ismember('ReferenciaX_mm', columnas)
    refX = datos.ReferenciaX_mm;
    tieneRefX = true;
else
    refX = zeros(size(t));
    tieneRefX = false;
end

if ismember('RefY_mm', columnas)
    refY = datos.RefY_mm;
    tieneRefY = true;
elseif ismember('ReferenciaY_mm', columnas)
    refY = datos.ReferenciaY_mm;
    tieneRefY = true;
else
    refY = zeros(size(t));
    tieneRefY = false;
end

% --- ERROR ---
if ismember('ErrorX_mm', columnas)
    errX = datos.ErrorX_mm;
    tieneErrX = true;
else
    errX = refX - posX;
    tieneErrX = false;
end

if ismember('ErrorY_mm', columnas)
    errY = datos.ErrorY_mm;
    tieneErrY = true;
else
    errY = refY - posY;
    tieneErrY = false;
end

% --- NO DETECCIONES ---
% Admite columna explicita ('NoDeteccion', 'Detectada') o infiere por NaN / saltos de dt
if ismember('NoDeteccion', columnas)
    noDeteccion = double(datos.NoDeteccion > 0);
    modoDeteccion = 'Columna NoDeteccion (CSV)';
elseif ismember('Detectada', columnas)
    noDeteccion = double(datos.Detectada == 0);
    modoDeteccion = 'Columna Detectada == 0 (CSV)';
elseif ismember('NoDeteccionesAcum', columnas)
    % Si guardas el contador acumulado en el CSV
    noDeteccion = [0; diff(datos.NoDeteccionesAcum) > 0];
    modoDeteccion = 'Incrementos en NoDeteccionesAcum (CSV)';
else
    % Inferencia automatica mientras no exista la columna:
    % 1) Si X_mm o Y_mm son NaN, O
    % 2) Si dt supera 2.5 veces la mediana (hueco temporal porque el bucle hizo 'continue')
    dtMediana = median(dt, 'omitnan');
    noDeteccion = double(isnan(posX) | isnan(posY) | (dt > 2.5 * dtMediana));
    modoDeteccion = 'Inferido (NaN o saltos de dt > 2.5x mediana)';
end
noDeteccionesAcum = cumsum(noDeteccion);

%% =========================================================
%% 5. GRAFICOS DEL EJE X
%% =========================================================
figure('Name', 'Control Eje X', 'NumberTitle', 'off', 'WindowStyle', 'docked', 'Color', 'w');
tiledlayout(4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

axX1 = nexttile;
plot(t, posX, 'b-', 'LineWidth', 1.4); hold on;
plot(t, refX, 'k--', 'LineWidth', 1.2);
grid on; ylabel('Pos [mm]');
if tieneRefX
    legend('Posicion X', 'Referencia X (CSV)', 'Location', 'best');
else
    legend('Posicion X', 'Referencia X (0 por defecto)', 'Location', 'best');
end
title('EJE X — Posicion y Referencia');

axX2 = nexttile;
plot(t, errX, 'r-', 'LineWidth', 1.3); hold on;
yline(0, '--k', 'HandleVisibility', 'off');
grid on; ylabel('Error [mm]');
title(ternario(tieneErrX, 'EJE X — Error (Leido de CSV)', 'EJE X — Error (Calculado: Ref_X - X)'));

axX3 = nexttile;
plot(t, velX, 'Color', [0 0.55 0.2], 'LineWidth', 1.3); hold on;
yline(0, '--k', 'HandleVisibility', 'off');
grid on; ylabel('V_x [mm/s]');
title('EJE X — Velocidad');

axX4 = nexttile;
plot(t, betaX, 'm-', 'LineWidth', 1.3); hold on;
yline(0, '--k', 'HandleVisibility', 'off');
grid on; ylabel('\beta_X [deg]'); xlabel('Tiempo [s]');
title('EJE X — Comando a Servos (\beta_X)');

linkaxes([axX1, axX2, axX3, axX4], 'x');

%% =========================================================
%% 6. GRAFICOS DEL EJE Y
%% =========================================================
figure('Name', 'Control Eje Y', 'NumberTitle', 'off', 'WindowStyle', 'docked', 'Color', 'w');
tiledlayout(4, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

axY1 = nexttile;
plot(t, posY, 'b-', 'LineWidth', 1.4); hold on;
plot(t, refY, 'k--', 'LineWidth', 1.2);
grid on; ylabel('Pos [mm]');
if tieneRefY
    legend('Posicion Y', 'Referencia Y (CSV)', 'Location', 'best');
else
    legend('Posicion Y', 'Referencia Y (0 por defecto)', 'Location', 'best');
end
title('EJE Y — Posicion y Referencia');

axY2 = nexttile;
plot(t, errY, 'r-', 'LineWidth', 1.3); hold on;
yline(0, '--k', 'HandleVisibility', 'off');
grid on; ylabel('Error [mm]');
title(ternario(tieneErrY, 'EJE Y — Error (Leido de CSV)', 'EJE Y — Error (Calculado: Ref_Y - Y)'));

axY3 = nexttile;
plot(t, velY, 'Color', [0 0.55 0.2], 'LineWidth', 1.3); hold on;
yline(0, '--k', 'HandleVisibility', 'off');
grid on; ylabel('V_y [mm/s]');
title('EJE Y — Velocidad');

axY4 = nexttile;
plot(t, betaY, 'm-', 'LineWidth', 1.3); hold on;
yline(0, '--k', 'HandleVisibility', 'off');
grid on; ylabel('\beta_Y [deg]'); xlabel('Tiempo [s]');
title('EJE Y — Comando a Servos (\beta_Y)');

linkaxes([axY1, axY2, axY3, axY4], 'x');

%% =========================================================
%% 7. GRAFICOS GENERALES (FPS, dt Y NO DETECCIONES)
%% =========================================================
figure('Name', 'Generales (FPS, dt, Deteccion)', 'NumberTitle', 'off', 'WindowStyle', 'docked', 'Color', 'w');
tiledlayout(3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');

% 7.1 FPS instantaneos y medios
axG1 = nexttile;
fpsMedio = mean(fps, 'omitnan');
plot(t, fps, 'Color', [0.1 0.45 0.8], 'LineWidth', 1.2); hold on;
yline(fpsMedio, 'r--', sprintf('Media: %.1f FPS', fpsMedio), 'LineWidth', 1.3, 'LabelHorizontalAlignment', 'left');
grid on; ylabel('FPS [Hz]');
title('GENERALES — Frecuencia de Procesamiento (FPS)');

% 7.2 Tiempo de muestreo (dt)
axG2 = nexttile;
dtMedioMs = mean(dt, 'omitnan') * 1000;
plot(t, dt * 1000, 'k-', 'LineWidth', 1.2); hold on;
yline(dtMedioMs, 'r--', sprintf('Media: %.2f ms', dtMedioMs), 'LineWidth', 1.3, 'LabelHorizontalAlignment', 'left');
grid on; ylabel('dt [ms]');
title('GENERALES — Tiempo entre Muestras (dt)');

% 7.3 No detecciones (eventos puntuales + contador acumulado)
axG3 = nexttile;
yyaxis left
stairs(t, noDeteccion, 'r-', 'LineWidth', 1.3);
ylim([-0.1 1.2]);
yticks([0 1]);
yticklabels({'Detectada (0)', 'Perdida (1)'});
ylabel('Estado');

yyaxis right
plot(t, noDeteccionesAcum, 'b--', 'LineWidth', 1.3);
ylabel('Acumulado [eventos]');

grid on; xlabel('Tiempo [s]');
title(sprintf('GENERALES — No Detecciones (Total: %d | %s)', sum(noDeteccion), modoDeteccion));

linkaxes([axG1, axG2, axG3], 'x');

%% FUNCION AUXILIAR LOCAL
function out = ternario(cond, valTrue, valFalse)
    if cond, out = valTrue; else, out = valFalse; end
end