%% SIMULACIÓN 2D BALL-ON-PLATE: CONTROLADOR LQI (LQR + INTEGRAL) + KALMAN
% Simula exactamente el controlador real con acción integral, anti-windup,
% retardo de cámara, fricción y saturación a ±7.5°.
% Mantiene el círculo objetivo de 1 cm (10 mm) visualizado en el centro.

clear; clc; close all;

%% 1. PARÁMETROS GENERALES Y ESCENARIO
tTotal_s       = 32.0;
animarEnVivo   = true;
x0_mm          = -18.5;
y0_mm          = -44.4;

% Empujón opcional a mitad de prueba (t = 16 s)
activarEmpujon = true;
tEmpujon_s     = 16.0;
dvxEmpujon     = 75.0;
dvyEmpujon     = 55.0;

%% 2. PARÁMETROS FÍSICOS DE LA MAQUETA Y CONTROLADOR LQI
rBase_mm            = 75.0;   % Radio útil del plato (mm)
rObjetivo_mm        = 10.0;   % Círculo objetivo < 1 cm (10 mm)
ku                  = 150.0;  % Ganancia física
amortig             = 0.35;   % Fricción viscosa rodando (1/s)

dt_nom              = 0.0334; % Periodo de cámara Iriun (~30 FPS)
retardoCamara_ms    = 175;    % Latencia de cámara (ms)
tauServo_s          = 0.065;  % Constante de tiempo del servo (65 ms)
holguraServo_deg    = 0.35;   % Backlash en engranajes (±0.35°)
friccionEstatica_deg= 1.05;   % Fricción estática (°)
ruidoCamara_mm      = 0.30;   % Ruido de detección (mm RMS)
betaMax             = 7.5;    % Saturación máxima del mando (°)

A = [0, 1; 0, -amortig];
B = [0; ku];
C = [1, 0];

M  = expm([A, B; zeros(1, 3)] * dt_nom);
Ad = M(1:2, 1:2);
Bd = M(1:2, 3);

% Sistema aumentado LQI: estado = [pos; vel; integral_pos]
Ad_aug = [Ad, zeros(2, 1); dt_nom, 0, 1];
Bd_aug = [Bd; 0];

% Ponderaciones LQI idénticas a tu código real
Q_lqi  = diag([0.140, 0.150, 0.0040]);
R_lqi  = 360.0;
intMax = 60.0; % Límite anti-windup

if exist('dlqr', 'file')
    K = dlqr(Ad_aug, Bd_aug, Q_lqi, R_lqi);
else
    P = Q_lqi;
    for i = 1:600
        P = Q_lqi + Ad_aug'*P*Ad_aug - (Ad_aug'*P*Bd_aug)/(R_lqi + Bd_aug'*P*Bd_aug)*(Bd_aug'*P*Ad_aug);
    end
    K = (R_lqi + Bd_aug'*P*Bd_aug) \ (Bd_aug'*P*Ad_aug);
end

Q_kal_base = diag([0.05, 260.0]);
R_kal      = 0.35^2;
Pk0 = Q_kal_base;
for i = 1:500
    Pk0 = Q_kal_base + Ad*Pk0*Ad' - (Ad*Pk0*C')/(R_kal + C*Pk0*C')*(C*Pk0*Ad');
end

fprintf('LQI Simulación Activo -> K_pos = %.4f | K_vel = %.4f | K_int = %.4f\n', K(1), K(2), K(3));

%% 3. INICIALIZACIÓN DE LA SIMULACIÓN FÍSICA (PASO 1 ms)
dt_fis = 0.001;
N = round(tTotal_s / dt_fis);
pasosCamara = round(dt_nom / dt_fis);
pasosRetardo = max(round((retardoCamara_ms / 1000) / dt_fis), 1);

xFis = x0_mm; yFis = y0_mm;
vxFis = 0.0; vyFis = 0.0;
servoX = 0.0; servoY = 0.0;
servoEffX = 0.0; servoEffY = 0.0;
betaX = 0.0; betaY = 0.0;

bufX = repmat(xFis, pasosRetardo, 1);
bufY = repmat(yFis, pasosRetardo, 1);

xEst = [xFis; 0];
yEst = [-yFis; 0];
intX = 0.0; intY = 0.0;
Pk_x = Pk0; Pk_y = Pk0;
tAntCam = 0.0;

hist_t    = zeros(N, 1);
hist_x    = zeros(N, 1);
hist_y    = zeros(N, 1);
hist_dist = zeros(N, 1);
hist_vel  = zeros(N, 1);

rng(42);

%% 4. VENTANA GRÁFICA
fig = figure('Name', 'Simulación Control LQI + Kalman - Ball on Plate', 'Position', [100, 80, 1200, 720], 'Color', 'w');
theta = linspace(0, 2*pi, 200);

subplot(2, 2, 1);
plot(rBase_mm*cos(theta), rBase_mm*sin(theta), 'k-', 'LineWidth', 2); hold on;
plot(rObjetivo_mm*cos(theta), rObjetivo_mm*sin(theta), 'g--', 'LineWidth', 1.8); % Círculo objetivo 1 cm
hTray = plot(xFis, yFis, 'b-', 'LineWidth', 1.1);
hBolaPlot = plot(xFis, yFis, 'ro', 'MarkerSize', 9, 'MarkerFaceColor', 'r');
axis equal; grid on;
xlim([-80, 80]); ylim([-80, 80]);
xlabel('X (mm)'); ylabel('Y (mm)');
title('Trayectoria 2D (Círculo verde = Objetivo < 1 cm)');
legend('Borde (75 mm)', 'Objetivo < 1 cm', 'Trayectoria', 'Bola', 'Location', 'northeast');

subplot(2, 2, 2);
hDistPlot = plot(NaN, NaN, 'b-', 'LineWidth', 1.4); hold on;
yline(rObjetivo_mm, 'g--', 'LineWidth', 1.5);
if activarEmpujon, xline(tEmpujon_s, 'r:', 'Empujón', 'LineWidth', 1.3); end
grid on; xlim([0, tTotal_s]); ylim([0, 75]);
xlabel('Tiempo (s)'); ylabel('Distancia al centro (mm)');
title('Distancia al Centro (Elimina sesgo con LQI)');

subplot(2, 2, 3);
hVelPlot = plot(NaN, NaN, 'm-', 'LineWidth', 1.3); hold on;
grid on; xlim([0, tTotal_s]); ylim([0, 110]);
xlabel('Tiempo (s)'); ylabel('Velocidad (mm/s)');
title('Velocidad de la Bola');

subplot(2, 2, 4);
hBxPlot = plot(NaN, NaN, 'b-', 'LineWidth', 1.1); hold on;
hByPlot = plot(NaN, NaN, 'r-', 'LineWidth', 1.1);
grid on; xlim([0, tTotal_s]); ylim([-8, 8]);
xlabel('Tiempo (s)'); ylabel('Ángulo (°)');
title('Mando de Inclinación (BetaX, BetaY)');
legend('BetaX', 'BetaY', 'Location', 'northeast');

%% 5. BUCLE PRINCIPAL DE SIMULACIÓN
for k = 1:N
    tAhora = (k - 1) * dt_fis;
    
    if activarEmpujon && (k == round(tEmpujon_s / dt_fis))
        vxFis = vxFis + dvxEmpujon;
        vyFis = vyFis + dvyEmpujon;
    end
    
    if mod(k - 1, pasosCamara) == 0
        dt = max(tAhora - tAntCam, 0.015);
        if k == 1, dt = dt_nom; end
        tAntCam = tAhora;
        
        xCam = bufX(1) + ruidoCamara_mm * randn();
        yCam = bufY(1) + ruidoCamara_mm * randn();
        errX = xCam; errY = -yCam;
        
        Ad_real = [1, dt; 0, exp(-amortig * dt)];
        Qk_real = Q_kal_base * (dt / dt_nom);
        
        % Kalman X
        xPred = Ad_real * xEst;
        Pk_x = Ad_real * Pk_x * Ad_real' + Qk_real;
        Kx = (Pk_x * C') / (C * Pk_x * C' + R_kal);
        xEst = xPred + Kx * (errX - C * xPred);
        Pk_x = (eye(2) - Kx * C) * Pk_x;
        
        % Kalman Y
        yPred = Ad_real * yEst;
        Pk_y = Ad_real * Pk_y * Ad_real' + Qk_real;
        Ky = (Pk_y * C') / (C * Pk_y * C' + R_kal);
        yEst = yPred + Ky * (errY - C * yPred);
        Pk_y = (eye(2) - Ky * C) * Pk_y;
        
        % Integrador LQI con anti-windup
        if abs(xEst(1)) < 35.0 && abs(xEst(2)) < 75.0
            intX = max(min(intX + xEst(1) * dt, intMax), -intMax);
        end
        if abs(yEst(1)) < 35.0 && abs(yEst(2)) < 75.0
            intY = max(min(intY + yEst(1) * dt, intMax), -intMax);
        end
        
        % Ley de control LQI saturada a ±7.5°
        betaX = max(min(K(1) * xEst(1) + K(2) * xEst(2) + K(3) * intX, betaMax), -betaMax);
        betaY = max(min(K(1) * yEst(1) + K(2) * yEst(2) + K(3) * intY, betaMax), -betaMax);
    end
    
    % Dinámica del servo
    servoX = servoX + (dt_fis / tauServo_s) * (betaX - servoX);
    servoY = servoY + (dt_fis / tauServo_s) * (betaY - servoY);
    
    if abs(servoX - servoEffX) > holguraServo_deg
        servoEffX = servoX - sign(servoX - servoEffX) * holguraServo_deg;
    end
    if abs(servoY - servoEffY) > holguraServo_deg
        servoEffY = servoY - sign(servoY - servoEffY) * holguraServo_deg;
    end
    
    % Dinámica física de la bola (con inclinación de equilibrio real)
    ax = -ku * (servoEffX - (-0.43)) - amortig * vxFis;
    ay = +ku * (servoEffY - (-0.10)) - amortig * vyFis;
    
    if (hypot(vxFis, vyFis) < 2.0) && (hypot(ax, ay) < friccionEstatica_deg * ku)
        vxFis = 0.0; vyFis = 0.0; ax = 0.0; ay = 0.0;
    end
    
    vxFis = vxFis + ax * dt_fis;
    vyFis = vyFis + ay * dt_fis;
    xFis = xFis + vxFis * dt_fis;
    yFis = yFis + vyFis * dt_fis;
    
    rActual = hypot(xFis, yFis);
    if rActual > rBase_mm
        nx = xFis / rActual; ny = yFis / rActual;
        xFis = nx * rBase_mm; yFis = ny * rBase_mm;
        vn = vxFis * nx + vyFis * ny;
        if vn > 0
            vxFis = vxFis - 1.3 * vn * nx;
            vyFis = vyFis - 1.3 * vn * ny;
        end
    end
    
    bufX = [bufX(2:end); xFis];
    bufY = [bufY(2:end); yFis];
    
    hist_t(k)    = tAhora;
    hist_x(k)    = xFis;
    hist_y(k)    = yFis;
    hist_dist(k) = rActual;
    hist_vel(k)  = hypot(vxFis, vyFis);
    
    if animarEnVivo && (mod(k, 150) == 0 || k == N) && isgraphics(fig)
        idxPlot = 1:10:k;
        set(hTray, 'XData', hist_x(idxPlot), 'YData', hist_y(idxPlot));
        set(hBolaPlot, 'XData', xFis, 'YData', yFis);
        set(hDistPlot, 'XData', hist_t(idxPlot), 'YData', hist_dist(idxPlot));
        set(hVelPlot, 'XData', hist_t(idxPlot), 'YData', hist_vel(idxPlot));
        set(hBxPlot, 'XData', hist_t(idxPlot), 'YData', hist_x);
        drawnow limitrate;
    end
end

fprintf('\n--- SIMULACIÓN LQI FINALIZADA ---\n');
fprintf('Distancia final al centro: %.2f mm\n', hist_dist(end));
fprintf('Tiempo total dentro del círculo de 1 cm (< 10 mm): %.1f %%\n', mean(hist_dist < rObjetivo_mm) * 100);