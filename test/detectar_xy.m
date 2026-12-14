
% Aislar SOLO el color rojo 
% Extraemos los 3 canales
R = img(:, :, 1);
G = img(:, :, 2);
B = img(:, :, 3);


soloRojo = R - max(G, B); 

%  Binarización con umbral 
bw = soloRojo > 60; 

% Limpiamos ruid
bw = bwareaopen(bw, 50); 
bw = imfill(bw, 'holes');

% Analizar las regiones detectadas
% Añadimos 'Solidity' y 'MajorAxisLength'/'MinorAxisLength' para descartar los cables largos
stats = regionprops(bw, 'Area', 'BoundingBox', 'Extent', 'Solidity', 'MajorAxisLength', 'MinorAxisLength', 'Centroid');

% resultados
figure;
subplot(1, 2, 1);
imshow(bw);
title('Máscara de Color Rojo Aislado');

subplot(1, 2, 2);
imshow(img);
title('Rectángulo Rojo Detectado');
hold on;

rectangulosEncontrados = 0;

for k = 1:length(stats)
    % Calculamos la proporción largo/ancho para ignorar los cables finos y alargados
    relacionAspecto = stats(k).MajorAxisLength / stats(k).MinorAxisLength;
    
    if stats(k).Solidity > 0.80 && relacionAspecto < 4
        rectangulosEncontrados = rectangulosEncontrados + 1;
        
        rectangle('Position', stats(k).BoundingBox, ...
                  'EdgeColor', 'g', ...
                  'LineWidth', 2);
              
        plot(stats(k).Centroid(1), stats(k).Centroid(2), 'y+', 'MarkerSize', 8);
    end
end

hold off;
fprintf('Se han detectado %d rectángulo(s) rojo(s).\n', rectangulosEncontrados);