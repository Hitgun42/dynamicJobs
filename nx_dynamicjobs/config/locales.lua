NX = NX or {}
NX.Locales = {
    es = {
        no_permission = 'No tienes permisos administrativos para abrir este panel.',
        not_on_duty = 'Debes estar de servicio para hacer esto.',
        too_far = 'Estás demasiado lejos del objetivo.',
        rate_limited = 'Espera un instante antes de volver a intentarlo.',
        cleaning_locked = 'Otro compañero ya está limpiando ese elemento.',
        cleaning_done = 'Limpieza completada (+$%d). Suciedad del local: %s%%',
        cleaning_cancelled = 'Limpieza cancelada.',
        offer_received = 'Nueva solicitud de %s: %s',
        offer_accepted = 'Solicitud aceptada. Sigue el marcador GPS.',
        offer_rejected = 'Solicitud rechazada.',
        offer_expired = 'La solicitud ha expirado.',
        mission_completed = 'Misión completada: %s. Pago entregado.',
        mission_cancelled = 'Misión cancelada.',
        mission_admin_cancelled = 'Un administrador ha cancelado tu misión activa.',
        no_active_mission = 'No tienes ninguna misión activa.',
        housing_help = 'Editor Housing 3D · [E] Añadir vértice · [BACKSPACE] Borrar último · [ENTER] Guardar zona · [ESC] Cancelar',
        housing_need_points = 'Necesitas al menos 3 vértices para cerrar la zona del establecimiento.',
        housing_saved = 'Zona estilo Housing capturada correctamente.',
        housing_cancelled = 'Editor de zona cancelado.',
        point_help = 'Colocación 3D · [E] Capturar posición · [Q/Z] Rotar · [ESC] Cancelar',
        tow_deliver_hint = 'Lleva el vehículo al Depósito Municipal marcado en el GPS y confirma la entrega.',
        tow_keys_given = 'Vehículo desbloqueado. Tienes acceso temporal para moverlo o subirlo a la grúa.',
        mech_inspect_done = 'Diagnóstico: %s (%s).',
        gps_updated = 'Ruta GPS marcada hacia tu objetivo.',
    },
    en = {
        no_permission = 'You do not have admin permissions to open this panel.',
        not_on_duty = 'You must be on duty to perform this action.',
        too_far = 'You are too far from the objective.',
        rate_limited = 'Please wait a moment before trying again.',
        cleaning_locked = 'Another employee is already cleaning this spot.',
        cleaning_done = 'Cleaned (+$%d). Business dirt level: %s%%',
        cleaning_cancelled = 'Cleaning cancelled.',
        offer_received = 'New %s request: %s',
        offer_accepted = 'Request accepted. Follow your GPS.',
        offer_rejected = 'Request declined.',
        offer_expired = 'Request expired.',
        mission_completed = 'Mission completed: %s. Reward paid.',
        mission_cancelled = 'Mission cancelled.',
        mission_admin_cancelled = 'An administrator cancelled your active mission.',
        no_active_mission = 'You have no active mission.',
        housing_help = '3D Housing Editor · [E] Add corner · [BACKSPACE] Undo · [ENTER] Save zone · [ESC] Cancel',
        housing_need_points = 'You need at least 3 corners to form a valid zone.',
        housing_saved = 'Housing zone captured successfully.',
        housing_cancelled = 'Zone editor cancelled.',
        point_help = '3D Placement · [E] Capture position · [Q/Z] Rotate · [ESC] Cancel',
        tow_deliver_hint = 'Take the vehicle to the Municipal Impound marked on your GPS and confirm delivery.',
        tow_keys_given = 'Vehicle unlocked. Temporary access granted to move or tow it.',
        mech_inspect_done = 'Diagnosis: %s (%s).',
        gps_updated = 'GPS route set to your objective.',
    },
}

function NX.L(key, ...)
    local lang = NX.Locales[NX.Config.Locale] or NX.Locales.es
    local text = lang[key] or NX.Locales.es[key] or key
    if select('#', ...) > 0 then
        return text:format(...)
    end
    return text
end
