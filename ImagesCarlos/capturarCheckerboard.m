clear; clc; close all;

%% Configuracion
numeroImagenes = 20;
carpeta = 'imagesCarlos';

%% Inicializar camara
cam = webcam('Iriun Webcam');
cam.Resolution = '640x480';

%% Crear carpeta para guardar las imagenes
if ~exist(carpeta,'dir')
    mkdir(carpeta);
end

%% Visualizar camara
preview(cam);
pause(2);

%% Capturar imagenes
for i = 1:numeroImagenes

    input(sprintf('Pulsa ENTER para capturar imagen %d/%d: ', ...
        i, numeroImagenes),'s');

    img = snapshot(cam);

    nombre = fullfile(carpeta,sprintf('Image%02d.png',i));

    imwrite(img,nombre);

    fprintf('Imagen guardada: %s\n',nombre);

end

%% Cerrar camara
closePreview(cam);
clear cam;

disp('Captura de imagenes finalizada');