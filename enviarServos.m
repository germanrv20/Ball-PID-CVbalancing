function enviarServos(puerto,q1,q2)

%% Limites

if q1 < 0 || q1 > 180
    error('Angulo q1 fuera de rango');
end

if q2 < 0 || q2 > 180
    error('Angulo q2 fuera de rango');
end


% mensaje

mensaje = sprintf('%.3f,%.3f',q1,q2);


% envio de angulos
writeline(puerto,mensaje);

end