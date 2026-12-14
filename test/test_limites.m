% Llevar a reposo horizontal y comprobar visualmente
moverPlataforma(0, 0, puerto);
pause(1);

% Probar las 4 esquinas máximas del controlador 
esquinas = [7.5, 7.5; 7.5, -7.5; -7.5, 7.5; -7.5, -7.5];
for i = 1:4
    moverPlataforma(esquinas(i,1), esquinas(i,2), puerto);
    pause(1.5);
end

% Volver al reposo horizontal
moverPlataforma(0, 0, puerto);