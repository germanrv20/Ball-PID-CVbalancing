function [centroBola_x, centroBola_y, centroBase_x, centroBase_y, radioBase, mmPorPixel, ...
          baseDetectada, bolaDetectada, infoBase] = detectarBolas(imagen)

%% Parametros de configuracion

cfg.paso = 3;

cfg.plateH = [0.55 0.75];
cfg.plateSmin = 0.40;
cfg.plateVmin = 0.15;

cfg.areaMinRelativa = 0.001;
cfg.circularidadMin = 0.80;

cfg.plot = true;

% Elementos estructurantes
persistent seC seM seO

if isempty(seC)
    seC = strel('disk', 1);
    seM = strel('disk', 3);
    seO = strel('disk', 1);
end

% Radio real de la plataforma
radioPlataforma_mm = 75;


%% Reducción de resolución para acelerar el procesamiento

sub = imagen(1:cfg.paso:end, 1:cfg.paso:end, :);


%% Segmentación de la plataforma azul en HSV

hsv = rgb2hsv(im2single(sub));

azul = hsv(:,:,1) >= cfg.plateH(1) & ...
       hsv(:,:,1) <= cfg.plateH(2) & ...
       hsv(:,:,2) >= cfg.plateSmin & ...
       hsv(:,:,3) >= cfg.plateVmin;



centroBola_x = NaN;
centroBola_y = NaN;
centroBase_x = NaN;
centroBase_y = NaN;

radioBase = NaN;
mmPorPixel = NaN;

baseDetectada = false;
bolaDetectada = false;

infoBase.baseDetectada    = false;
infoBase.centroBase       = [NaN, NaN];
infoBase.semiejeMayor     = NaN;
infoBase.semiejeMenor     = NaN;
infoBase.orientacionMayor = NaN;
infoBase.excentricidad    = NaN;
infoBase.radioBase        = NaN;
infoBase.mmPorPixel       = NaN;

bolas = false(size(azul));


%% Deteccion de la base azul
azulCerrado = imclose(azul, seC);

base = bwareafilt(azulCerrado, 1);

if any(base(:))

    baseDetectada = true;

    hull = bwconvhull(base);

    % Obtener centro, diametro y geometria de elipse en una sola llamada
    pl = regionprops(hull, 'Centroid', 'EquivDiameter', ...
                           'MajorAxisLength', 'MinorAxisLength', ...
                           'Orientation', 'Eccentricity');

    ccBase = pl(1).Centroid;

    centroBase = 1 + (ccBase - 1) * cfg.paso;
    centroBase_x = centroBase(1);
    centroBase_y = centroBase(2);

    semiejeMayor = (pl(1).MajorAxisLength / 2) * cfg.paso;
    semiejeMenor = (pl(1).MinorAxisLength / 2) * cfg.paso;

    radioBase = semiejeMayor;

    % Conversion de pixeles a milimetros
    mmPorPixel = radioPlataforma_mm / radioBase;

    % Guardar datos geometricos de la base para reutilizarlos fuera
    infoBase.baseDetectada    = true;
    infoBase.centroBase       = centroBase;
    infoBase.semiejeMayor     = semiejeMayor;
    infoBase.semiejeMenor     = semiejeMenor;
    infoBase.orientacionMayor = pl(1).Orientation;
    infoBase.excentricidad    = pl(1).Eccentricity;
    infoBase.radioBase        = radioBase;
    infoBase.mmPorPixel       = mmPorPixel;


    %% Deteccion de la bola: interior de la plataforma que no es azul


    roi = imerode(hull, seM);

  
    bolas = roi & ~azul;

    % Area minima de una posible bola
    radioBaseReducido = radioBase / cfg.paso;

    areaBase = pi * radioBaseReducido^2;

    areaMinima = cfg.areaMinRelativa * areaBase;


    bolas = imopen(bolas, seO);
    bolas = bwareaopen(bolas, ceil(areaMinima));


    %% Selección de la bola (solo una)

    stats = regionprops(bolas, ...
        'Area', 'Centroid', 'Perimeter', 'BoundingBox');

    if ~isempty(stats)

        %  propiedades
        areas = [stats.Area];
        perimetros = [stats.Perimeter];

        ancho = arrayfun(@(s) s.BoundingBox(3), stats);
        alto  = arrayfun(@(s) s.BoundingBox(4), stats);


        circularidad = 4*pi*areas ./ (perimetros.^2);
        relacion = min(ancho, alto) ./ max(ancho, alto);
        extension = areas ./ (ancho .* alto);

        validas = areas >= areaMinima & ...
                  circularidad >= 0.80 & ...
                  relacion >= 0.85 & ...
                  extension <= 0.90;

        % Sustituir las areas no validas por cero
        areasValidas = areas;
        areasValidas(~validas) = 0;

        % Buscar la region valida de mayor area
        [areaMaxima, idx] = max(areasValidas);

        if areaMaxima > 0

            % Obtener centro de la bola
            ccBola = stats(idx).Centroid;

            centroBola = 1 + (ccBola - 1) * cfg.paso;

            bolaDetectada = true;
            centroBola_x = centroBola(1);
            centroBola_y = centroBola(2);

        end

    end
end

end