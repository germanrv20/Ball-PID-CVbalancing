function salida = registroControlPD(accion, varargin)
% REGISTROCONTROLPD Gestiona el registro de telemetria del controlador.
%
% Uso:
%   registroControlPD('iniciar')
%   registroControlPD('guardar', [t, errX, errY, dist, vx, vy, betaX, betaY, refX, refY, -errX, -errY, detectada])
%   archivo = registroControlPD('finalizar')
%   registroControlPD('cancelar')
%
% Los CSV se guardan automaticamente en la carpeta ./registros

persistent datos idx maxFrames

numCols = 13;
salida = [];

switch lower(accion)

    case 'iniciar'

        % 10 minutos a 30 FPS
        maxFrames = 30 * 60 * 10;

        % Columnas (13):
        % tAhora, errX, errY, hypot(errX,errY), xEst(2), yEst(2),
        % betaX, betaY, refX, refY, -errX, -errY, bolaDetectada
        datos = nan(maxFrames, numCols);
        idx = 0;


    case 'guardar'

        if isempty(datos)
            error('El registro no esta iniciado. Usa registroControlPD(''iniciar'').');
        end

        if isempty(varargin)
            error('Falta el vector de datos a guardar.');
        end

        fila = varargin{1}(:).';   % Asegurar vector fila (1x13)

        if numel(fila) ~= numCols
            error('Cada registro debe contener %d valores (recibidos: %d).', numCols, numel(fila));
        end

        idx = idx + 1;

        % Ampliar memoria si se superan los 10 minutos
        if idx > size(datos, 1)
            ampliacion = 30 * 60 * 5;   % 5 minutos extra
            datos = [datos; nan(ampliacion, numCols)];
        end

        datos(idx, :) = fila;


    case 'finalizar'

        if isempty(datos) || isempty(idx) || idx == 0
            salida = '';
            datos = [];
            idx = [];
            maxFrames = [];
            return;
        end

        datosValidos = datos(1:idx, :);

        tabla = array2table(datosValidos, ...
            'VariableNames', { ...
            'Tiempo_s', ...
            'X_mm', ...
            'Y_mm', ...
            'DistanciaCentro_mm', ...
            'Vx_mm_s', ...
            'Vy_mm_s', ...
            'BetaX_deg', ...
            'BetaY_deg', ...
            'RefX_mm', ...
            'RefY_mm', ...
            'ErrInvX_mm', ...
            'ErrInvY_mm', ...
            'BolaDetectada'});

        % Crear carpeta de registros si no existe
        carpetaRegistros = fullfile(pwd, 'registros');

        if ~exist(carpetaRegistros, 'dir')
            mkdir(carpetaRegistros);
        end

        marcaTiempo = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));

        nombreArchivo = ['controlPD_' marcaTiempo '.csv'];

        rutaArchivo = fullfile(carpetaRegistros, nombreArchivo);

        writetable(tabla, rutaArchivo);

        salida = rutaArchivo;

        % Limpiar memoria persistente para el siguiente ensayo
        datos = [];
        idx = [];
        maxFrames = [];


    case 'cancelar'

        datos = [];
        idx = [];
        maxFrames = [];


    otherwise

        error('Accion desconocida: %s', accion);

end

end