#!/usr/bin/env python3
"""
generar-carpetas.py — carpetas azules de Aurora (vectoriales) y los iconos de línea de la
barra lateral del explorador.

  - scalable/places : carpetas grandes (vistas de archivos, escritorio). Azul suave con el
                      dibujo de la carpeta en relieve (documentos, descargas, música...).
  - lineas/places   : iconos de línea finos para la barra lateral (16-24 px), del color del texto.
                      Se generan para Aurora (claro) y AuroraOscuro.

Uso: python3 generar-carpetas.py
"""
from pathlib import Path

ICONOS = Path(__file__).resolve().parent.parent / "iconos"

# Dibujos de línea (24x24) compartidos por las carpetas y la barra lateral
GLIFOS = {
    "documentos": '<path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><path d="M14 3v5h5M9 13h6M9 17h4"/>',
    "comprimir": '<path d="M12 4v10M8 10.5 12 14.5l4-4M5 19h14"/>',
    "descargas": '<circle cx="12" cy="12" r="9"/><path d="M12 7.5v8M8.5 12.5 12 16l3.5-3.5"/>',
    "imagenes": '<rect x="3" y="4.5" width="18" height="15" rx="2.5"/><circle cx="9" cy="10" r="1.6"/><path d="m21 16-5-5-9 8.5"/>',
    "musica": '<path d="M9 18V5l11-2v13"/><circle cx="6.5" cy="18" r="2.5"/><circle cx="17.5" cy="16" r="2.5"/>',
    "videos": '<rect x="3" y="5" width="18" height="14" rx="2.5"/><path d="m10 9 5 3-5 3z"/>',
    "escritorio": '<rect x="3" y="4" width="18" height="12" rx="2"/><path d="M8 20h8M12 16v4"/>',
    "casa": '<path d="M4 11 12 4l8 7v8a1.5 1.5 0 0 1-1.5 1.5H15v-6H9v6H5.5A1.5 1.5 0 0 1 4 19z"/>',
    "plantillas": '<rect x="4" y="4" width="16" height="16" rx="2"/><path d="M4 9h16M9 9v11"/>',
    "publica": '<circle cx="9" cy="8" r="3"/><path d="M3.5 19a5.5 5.5 0 0 1 11 0M16 5.5a3 3 0 0 1 0 5M17.5 14a5 5 0 0 1 3.5 5"/>',
    "nube": '<path d="M7 18a4.5 4.5 0 0 1-.6-8.96A6 6 0 0 1 18 9.5a4 4 0 0 1-.5 8.5z"/>',
    "codigo": '<path d="m8 8-4 4 4 4M16 8l4 4-4 4M13.5 5l-3 14"/>',
    "carpeta": '<path d="M3 7.5a2 2 0 0 1 2-2h3.6l2 2H19a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>',
    "papelera": '<path d="M4 7h16M10 11v6M14 11v6M6 7l1 12a2 2 0 0 0 2 2h6a2 2 0 0 0 2-2l1-12M9 7V4.5a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1V7"/>',
    "disco": '<rect x="3" y="13" width="18" height="7" rx="2"/><path d="M5 13 7.5 5h9L19 13M16.5 16.5h.01"/>',
    "movil": '<rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M11 18.5h2"/>',
    "red": '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/>',
    "reciente": '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
    "wifi": '<path d="M3 9.500a13 13 0 0 1 18 0M6.300 13a8.300 8.300 0 0 1 11.400 0M9.500 16.300a3.700 3.700 0 0 1 5 0"/><circle cx="12" cy="19.300" r=".5"/>',
    "sonido": '<path d="M4 9.500h3.500L12 5.500v13l-4.500-4H4z"/><path d="M15.500 9a4.200 4.200 0 0 1 0 6M18.300 6.500a8 8 0 0 1 0 11"/>',
    # iconos de apps para la barra de arriba (bandeja): de línea, como el resto
    "spotify": '<circle cx="12" cy="12" r="9"/><path d="M7.5 9.6c3-.9 6.4-.6 9 .9M8 12.6c2.5-.7 5.2-.4 7.3.8M8.6 15.4c2-.5 4-.3 5.6.6"/>',
    "claude": '<path d="M12 3.5v17M3.5 12h17M6 6l12 12M18 6 6 18"/>',
    "steam": '<circle cx="12" cy="12" r="9"/><circle cx="15" cy="9.5" r="2.4"/><path d="m13.3 11.2-4 3.4"/><circle cx="8.3" cy="15.4" r="1.6"/>',
    "dropbox": '<path d="m7.5 4 4.5 3-4.5 3L3 7zM16.5 4 21 7l-4.5 3L12 7zM7.5 10l4.5 3-4.5 3L3 13zM16.5 10l4.5 3-4.5 3L12 13zM8 17.5l4 2.5 4-2.5"/>',
    "discord": '<path d="M7 6.5c1.5-.7 3-1 5-1s3.5.3 5 1c1.8 2.6 2.7 5.6 2.5 9-1.4 1.1-2.9 1.8-4.5 2.2l-1-1.8M7 6.5C5.2 9.1 4.3 12.1 4.5 15.5 5.9 16.6 7.4 17.3 9 17.7l1-1.8"/><circle cx="9.5" cy="12" r="1"/><circle cx="14.5" cy="12" r="1"/>',
    "obs": '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="8" r="2"/><circle cx="8.6" cy="14" r="2"/><circle cx="15.4" cy="14" r="2"/>',
    "whatsapp": '<path d="M4 20l1.3-4A8.5 8.5 0 1 1 8.4 19z"/><path d="M9.3 8.6c.2-.4.6-.4.9-.2l.8 1.5c.1.3 0 .6-.3.8l-.4.4c.5 1.1 1.4 2 2.5 2.5l.4-.4c.2-.3.5-.4.8-.3l1.5.8c.3.2.3.6-.1.9-.9.9-2.4.9-4.2-.6-1.8-1.5-2.8-3.6-1.9-5.4z"/>',
    "telegram": '<path d="m21 4-18 7 6 2.3M21 4l-3.2 16-8.8-6.7M21 4 9 13.3V19l3-3.2"/>',
    # acciones de los menús (clic derecho, menús de las apps)
    "nuevo": '<path d="M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8z"/><path d="M14 3v5h5M12 11v6M9 14h6"/>',
    "carpeta-nueva": '<path d="M3 7.5a2 2 0 0 1 2-2h3.6l2 2H19a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/><path d="M12 10.5v5M9.5 13h5"/>',
    "pegar": '<rect x="5" y="4.5" width="14" height="17" rx="2"/><path d="M9 4.5v-1a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v1M9 4.5h6"/>',
    "copiar": '<rect x="8.5" y="8.5" width="12" height="12" rx="2"/><path d="M15.5 8.5V5.5a2 2 0 0 0-2-2h-8a2 2 0 0 0-2 2v8a2 2 0 0 0 2 2h3"/>',
    "cortar": '<circle cx="6" cy="6.5" r="2.5"/><circle cx="6" cy="17.5" r="2.5"/><path d="M20 4.5 8 15.5M14.5 13.5 20 19.5M8 8.5l3.5 3.2"/>',
    "deshacer": '<path d="M9 14 4 9l5-5"/><path d="M4 9h10.5a5.5 5.5 0 0 1 0 11H11"/>',
    "rehacer": '<path d="m15 14 5-5-5-5"/><path d="M20 9H9.5a5.5 5.5 0 0 0 0 11H13"/>',
    "ordenar": '<rect x="4" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="1.5"/>',
    "orden": '<path d="M7 4v16M3.5 16.5 7 20l3.5-3.5M17 20V4M13.5 7.5 17 4l3.5 3.5"/>',
    "lapiz": '<path d="M16.5 3.5a2.1 2.1 0 0 1 3 3L8 18l-4 1 1-4z"/><path d="m14.5 5.5 3 3"/>',
    "fondo": '<rect x="3" y="4.5" width="18" height="15" rx="2.5"/><circle cx="9" cy="10" r="1.6"/><path d="m21 16-5-5-9 8.5"/>',
    "pantalla": '<rect x="3" y="4" width="18" height="12" rx="2"/><path d="M8 20h8M12 16v4"/>',
    "info": '<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8h.01"/>',
    "buscar": '<circle cx="10.5" cy="10.5" r="6.5"/><path d="m20 20-4.8-4.8"/>',
    "recargar": '<path d="M20 12a8 8 0 1 1-2.3-5.6M20 4v4.5h-4.5"/>',
    "mas": '<path d="M12 5v14M5 12h14"/>',
    "menos": '<path d="M5 12h14"/>',
    "cerrar": '<path d="M6 6l12 12M18 6 6 18"/>',
    "estrella": '<path d="m12 3.5 2.6 5.3 5.9.9-4.3 4.1 1 5.8-5.2-2.7-5.2 2.7 1-5.8-4.3-4.1 5.9-.9z"/>',
    "guardar": '<path d="M12 4v11M7.5 10.5 12 15l4.5-4.5"/><path d="M4 16v2a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-2"/>',
    "abrir": '<path d="M3 7.5a2 2 0 0 1 2-2h3.6l2 2H17a2 2 0 0 1 2 2V11"/><path d="M3 18 5.5 11h16L19 18.5H4.5A1.5 1.5 0 0 1 3 17z"/>',
    "ajustes": '<circle cx="12" cy="12" r="3"/><path d="M12 2.8v2.4M12 18.8v2.4M2.8 12h2.4M18.8 12h2.4M5.5 5.5l1.7 1.7M16.8 16.8l1.7 1.7M5.5 18.5l1.7-1.7M16.8 7.2l1.7-1.7"/>',
    "seleccionar": '<rect x="4" y="4" width="16" height="16" rx="2.5" stroke-dasharray="3 2.4"/><path d="m8.5 12 2.5 2.5 4.5-5"/>',
    "puntos": '<circle cx="6" cy="12" r="1.1"/><circle cx="12" cy="12" r="1.1"/><circle cx="18" cy="12" r="1.1"/>',
    "atras": '<path d="m14.5 5.5-6.5 6.5 6.5 6.5"/>',
    "adelante": '<path d="m9.5 5.5 6.5 6.5-6.5 6.5"/>',
    "arriba": '<path d="m5.5 14.5 6.5-6.5 6.5 6.5"/>',
    "lista": '<path d="M9 6.5h11M9 12h11M9 17.5h11M4.5 6.5h.01M4.5 12h.01M4.5 17.5h.01"/>',
    "tabla": '<rect x="3.5" y="4.5" width="17" height="15" rx="2.5"/><path d="M3.5 9.5h17M3.5 14.5h17M9.5 9.5v10"/>',
    "dividir": '<rect x="3.5" y="4.5" width="17" height="15" rx="2.5"/><path d="M12 4.5v15"/>',
    "filtro": '<path d="M4 5.5h16l-6 7.5v5l-4 2v-7z"/>',
    "terminal": '<rect x="3" y="4.5" width="18" height="15" rx="2.5"/><path d="m7.5 9.5 3 2.5-3 2.5M12.5 15h4"/>',
    "compartir": '<path d="M12 3.5v11M8 7.5l4-4 4 4"/><path d="M8.5 10.5H7a2 2 0 0 0-2 2V19a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2v-6.5a2 2 0 0 0-2-2h-1.5"/>',
    "etiqueta": '<path d="M3.5 12.2V5a1.5 1.5 0 0 1 1.5-1.5h7.2l8.3 8.3a1.5 1.5 0 0 1 0 2.1l-6.4 6.4a1.5 1.5 0 0 1-2.1 0z"/><circle cx="8" cy="8" r="1.3"/>',
    "avisos": '<path d="M6 16V11a6 6 0 0 1 12 0v5l1.5 2h-15zM10 20.5a2 2 0 0 0 4 0"/>',
}

# nombre del icono (estándar freedesktop/KDE) -> dibujo que lleva la carpeta (None = carpeta lisa)
CARPETAS = {
    "folder": None, "inode-directory": None, "folder-blue": None, "folder-open": None,
    "folder-documents": "documentos", "folder-download": "descargas", "folder-downloads": "descargas",
    "folder-pictures": "imagenes", "folder-images": "imagenes", "folder-music": "musica",
    "folder-videos": "videos", "folder-video": "videos", "folder-desktop": "escritorio",
    "user-desktop": "escritorio", "user-home": "casa", "folder-home": "casa",
    "folder-templates": "plantillas", "folder-publicshare": "publica", "folder-public": "publica",
    "folder-dropbox": "nube", "folder-cloud": "nube", "folder-development": "codigo", "folder-code": "codigo",
}

# barra lateral (iconos de línea)
LINEAS = {
    "user-home": "casa", "folder-home": "casa", "user-desktop": "escritorio", "folder-desktop": "escritorio",
    "folder-documents": "documentos", "folder-download": "descargas", "folder-downloads": "descargas",
    "folder-pictures": "imagenes", "folder-images": "imagenes", "folder-music": "musica",
    "folder-videos": "videos", "folder-video": "videos", "folder-templates": "plantillas",
    "folder-publicshare": "publica", "folder-public": "publica", "folder-dropbox": "nube",
    "folder-cloud": "nube", "user-trash": "papelera", "user-trash-full": "papelera",
    "drive-harddisk": "disco", "drive-harddisk-root": "disco", "drive-partition": "disco",
    "smartphone": "movil", "phone": "movil", "kdeconnect": "movil", "network-workgroup": "red",
    "folder-network": "red", "document-open-recent": "reciente", "folder-development": "codigo",
}

# los mismos dibujos con su color, para Inicio, Documentos, Descargas... (los pone aurora-lugares)
LUGARES = {
    "aurora-lugar-inicio": ("casa", "#7c4dff"), "aurora-lugar-escritorio": ("escritorio", "#2e8bff"),
    "aurora-lugar-documentos": ("documentos", "#ff9f0a"), "aurora-lugar-descargas": ("descargas", "#34c759"),
    "aurora-lugar-imagenes": ("imagenes", "#ff2d78"), "aurora-lugar-musica": ("musica", "#ff453a"),
    "aurora-lugar-videos": ("videos", "#8b5cff"), "aurora-lugar-dropbox": ("nube", "#2e8bff"),
    "aurora-lugar-red": ("red", "#22b8e0"),
    # KDE pone siempre estos dos nombres a la papelera, según esté vacía o llena
    "user-trash": ("papelera", "#8e8ea0"), "user-trash-full": ("papelera", "#8e8ea0"),
}

# bandeja de la barra de arriba: nombres que usan las apps para su icono pequeño
BANDEJA = {
    "aurora-wifi-symbolic": "wifi", "aurora-sonido-symbolic": "sonido", "aurora-portapapeles-symbolic": "pegar",
    "spotify-indicator": "spotify", "spotify-client": "spotify", "spotify": "spotify",
    "spotify-linux-16": "spotify", "spotify-linux-22": "spotify", "spotify-linux-24": "spotify", "spotify-linux-32": "spotify",
    "claude": "claude", "claude-desktop": "claude", "claude-tray": "claude",
    "steam": "steam", "steam_tray": "steam", "steam_tray_mono": "steam",
    "dropbox": "dropbox", "dropboxstatus-idle": "dropbox", "dropboxstatus-busy": "dropbox",
    "dropboxstatus-busy2": "dropbox", "dropboxstatus-logo": "dropbox", "dropboxstatus-x": "dropbox",
    "discord": "discord", "discord-tray": "discord",
    "obs-tray": "obs", "obs-tray-active": "obs", "com.obsproject.Studio": "obs",
    "kdeconnect": "movil", "kdeconnectindicator": "movil", "kdeconnectindicatordark": "movil", "kdeconnect-tray": "movil",
    "whatsapp": "whatsapp", "whatsapp-tray": "whatsapp", "zapzap": "whatsapp", "com.rtosta.zapzap": "whatsapp",
    "telegram": "telegram", "telegram-panel": "telegram", "org.telegram.desktop": "telegram",
}

# acciones de los menús: el mismo trazo fino que la barra lateral (en vez de los iconos rellenos de KDE)
ACCIONES = {
    "document-new": "nuevo", "folder-new": "carpeta-nueva", "edit-paste": "pegar", "edit-copy": "copiar",
    "edit-cut": "cortar", "edit-undo": "deshacer", "edit-redo": "rehacer",
    "view-list-icons": "ordenar", "view-grid": "ordenar", "view-grid-symbolic": "ordenar",
    "view-sort": "orden", "view-sort-ascending": "orden", "view-sort-descending": "orden",
    "document-edit": "lapiz", "edit-entry": "lapiz", "edit-rename": "lapiz", "entry-edit": "lapiz",
    "preferences-desktop-wallpaper": "fondo", "preferences-desktop-display": "pantalla",
    "preferences-desktop-display-randr": "pantalla", "video-display": "pantalla",
    "document-properties": "info", "help-about": "info", "dialog-information": "info",
    "edit-find": "buscar", "system-search": "buscar", "view-refresh": "recargar",
    "list-add": "mas", "list-remove": "menos", "window-close": "cerrar", "edit-delete": "papelera",
    "edit-delete-shred": "papelera", "trash-empty": "papelera", "bookmark-new": "estrella",
    "emblem-favorite": "estrella", "document-save": "guardar", "document-save-as": "guardar",
    "document-open": "abrir", "document-open-folder": "abrir", "configure": "ajustes",
    "settings-configure": "ajustes", "edit-select-all": "seleccionar",
    # barra de herramientas de Archivos (como la maqueta)
    "application-menu": "puntos", "open-menu-symbolic": "puntos", "overflow-menu": "puntos",
    "go-previous": "atras", "go-next": "adelante", "go-up": "arriba", "go-home": "casa",
    "view-list-details": "lista", "view-list-tree": "tabla", "view-split-left-right": "dividir",
    "view-filter": "filtro", "document-share": "compartir",
    "emblem-shared-symbolic": "compartir",
    "archive-insert": "comprimir", "archive-insert-directory": "comprimir",
    "user-trash": "papelera", "edit-trash": "papelera", "trash": "papelera", "tag": "etiqueta", "tag-symbolic": "etiqueta",
}


# Iconos de documentos (vista de archivos): hoja blanca con la esquina doblada, unas rayitas grises
# y una etiqueta de color con el tipo (PDF, DOC, XLS...), como en la maqueta de Archivos.
ROJO, AZUL, VERDE, NARANJA, AMBAR, ROSA, VIOLETA, GRIS, CIAN = (
    "#e5484d", "#2f74d6", "#1f9d55", "#ef6c2c", "#f29a0f", "#d4469f", "#7b4dff", "#5f6577", "#0e9fb3")
DOCUMENTOS = {
    "application-pdf": ("PDF", ROJO),
    "application-msword": ("DOC", AZUL),
    "application-vnd.openxmlformats-officedocument.wordprocessingml.document": ("DOC", AZUL),
    "application-vnd.oasis.opendocument.text": ("ODT", AZUL),
    "application-rtf": ("RTF", AZUL),
    "x-office-document": ("DOC", AZUL),
    "application-vnd.ms-excel": ("XLS", VERDE),
    "application-vnd.openxmlformats-officedocument.spreadsheetml.sheet": ("XLS", VERDE),
    "application-vnd.oasis.opendocument.spreadsheet": ("ODS", VERDE),
    "text-csv": ("CSV", VERDE),
    "x-office-spreadsheet": ("XLS", VERDE),
    "application-vnd.ms-powerpoint": ("PPT", NARANJA),
    "application-vnd.openxmlformats-officedocument.presentationml.presentation": ("PPT", NARANJA),
    "application-vnd.oasis.opendocument.presentation": ("ODP", NARANJA),
    "x-office-presentation": ("PPT", NARANJA),
    "image-svg+xml": ("SVG", AMBAR),
    "image-svg+xml-compressed": ("SVG", AMBAR),
    "image-jpeg": ("JPG", ROSA),
    "image-png": ("PNG", ROSA),
    "image-webp": ("WEBP", ROSA),
    "image-gif": ("GIF", ROSA),
    "image-x-generic": ("IMG", ROSA),
    "text-markdown": ("MD", GRIS),
    "text-x-markdown": ("MD", GRIS),
    "text-plain": ("TXT", GRIS),
    "text-x-generic": ("TXT", GRIS),
    "application-zip": ("ZIP", VIOLETA),
    "application-x-7z-compressed": ("7Z", VIOLETA),
    "application-x-rar": ("RAR", VIOLETA),
    "application-vnd.rar": ("RAR", VIOLETA),
    "application-x-tar": ("TAR", VIOLETA),
    "application-x-compressed-tar": ("TGZ", VIOLETA),
    "application-gzip": ("GZ", VIOLETA),
    "application-x-xz-compressed-tar": ("TXZ", VIOLETA),
    "text-html": ("HTML", NARANJA),
    "text-css": ("CSS", AZUL),
    "application-javascript": ("JS", AMBAR),
    "text-javascript": ("JS", AMBAR),
    "application-json": ("JSON", GRIS),
    "text-x-python": ("PY", AZUL),
    "text-x-python3": ("PY", AZUL),
    "application-x-shellscript": ("SH", GRIS),
    "text-x-script": ("SH", GRIS),
    "audio-mpeg": ("MP3", CIAN),
    "audio-x-wav": ("WAV", CIAN),
    "audio-flac": ("FLAC", CIAN),
    "audio-x-generic": ("AUDIO", CIAN),
    "video-mp4": ("MP4", ROJO),
    "video-x-matroska": ("MKV", ROJO),
    "video-x-generic": ("VIDEO", ROJO),
    "application-x-ms-dos-executable": ("EXE", GRIS),
    "application-x-msdownload": ("EXE", GRIS),
    "application-x-msi": ("MSI", GRIS),
    "application-vnd.debian.binary-package": ("DEB", GRIS),
    "application-x-iso9660-image": ("ISO", GRIS),
    "application-octet-stream": (None, None),
    "application-x-generic": (None, None),
    "unknown": (None, None),
}


def documento(etiqueta, color):
    # hoja de 40x54 centrada en 64x64, con sombra finita para que se vea sobre fondo blanco
    placa = ""
    if etiqueta:
        ancho = 9 + 6.3 * len(etiqueta)
        x = 32 - ancho / 2
        placa = (f'<rect x="{x:.2f}" y="39" width="{ancho:.2f}" height="11" rx="2.6" fill="{color}"/>'
                 f'<text x="32" y="47.1" text-anchor="middle" font-family="Inter, sans-serif" font-weight="700" '
                 f'font-size="8" letter-spacing="0.3" fill="#ffffff">{etiqueta}</text>')
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<defs><linearGradient id="hoja" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffffff"/><stop offset="1" stop-color="#f4f4f8"/></linearGradient></defs>
<path d="M14.5 6h24.3L50 17.2V56a3 3 0 0 1-3 3H14.5a3 3 0 0 1-3-3V9a3 3 0 0 1 3-3z" fill="#000" fill-opacity="0.10" transform="translate(0 0.8)"/>
<path d="M14.5 5.5h24.3L50.5 17.2V55.5a3 3 0 0 1-3 3H14.5a3 3 0 0 1-3-3v-47a3 3 0 0 1 3-3z" fill="url(#hoja)" stroke="#000" stroke-opacity="0.09" stroke-width="0.8"/>
<path d="M38.8 5.5v8.7a3 3 0 0 0 3 3h8.7" fill="#e7e6ef"/>
<g stroke="#b9b8c8" stroke-width="1.6" stroke-linecap="round"><path d="M18 17h15"/><path d="M18 22.5h26"/><path d="M18 28h26"/><path d="M18 33.5h18"/></g>
{placa}
</svg>
'''


def carpeta(glifo):
    # Carpeta azul: pestaña de atrás, frente con degradado y brillo arriba; el dibujo va en relieve
    dibujo = ""
    if glifo:
        dibujo = (f'<g transform="translate(20 23.5)" fill="none" stroke="#2f74d6" stroke-opacity="0.78" '
                  f'stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">{GLIFOS[glifo]}</g>')
    return f'''<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">
<defs>
<linearGradient id="atras" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5aa6ff"/><stop offset="1" stop-color="#3a86f5"/></linearGradient>
<linearGradient id="frente" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#93c8ff"/><stop offset="1" stop-color="#55a2ff"/></linearGradient>
</defs>
<path d="M6 14a4 4 0 0 1 4-4h14.5a3 3 0 0 1 2.1.9l3.2 3.2a3 3 0 0 0 2.1.9H54a4 4 0 0 1 4 4v28a4 4 0 0 1-4 4H10a4 4 0 0 1-4-4z" fill="url(#atras)"/>
<path d="M6 23a4 4 0 0 1 4-4h44a4 4 0 0 1 4 4v24a4 4 0 0 1-4 4H10a4 4 0 0 1-4-4z" fill="url(#frente)"/>
<path d="M6.6 22.6a4 4 0 0 1 3.4-3.1h44a4 4 0 0 1 3.4 3.1" fill="none" stroke="#ffffff" stroke-opacity="0.55" stroke-width="1"/>
{dibujo}
</svg>
'''


def linea(glifo, color):
    # «ColorScheme-Text»: KDE lo pinta del color del texto (oscuro en claro, claro en oscuro) y,
    # cuando la fila está seleccionada (fondo violeta), en blanco, para que no desaparezca.
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'
            f'<style id="current-color-scheme" type="text/css">.ColorScheme-Text {{ color:{color}; }}</style>'
            f'<g class="ColorScheme-Text" fill="none" stroke-opacity="0.82" stroke="currentColor" stroke-width="1.7" '
            f'stroke-linecap="round" stroke-linejoin="round">{GLIFOS[glifo]}</g></svg>\n')


def linea_color(glifo, color):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'
            f'<g fill="none" stroke="{color}" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">'
            f'{GLIFOS[glifo]}</g></svg>\n')


def asegurar_directorio(tema, directorio, bloque, primero=False):
    idx = ICONOS / tema / "index.theme"
    texto = idx.read_text(encoding="utf-8")
    lineas = texto.splitlines()
    for i, l in enumerate(lineas):
        if l.startswith("Directories="):
            lista = [d for d in l.split("=", 1)[1].split(",") if d and d != directorio]
            lista = [directorio] + lista if primero else lista + [directorio]
            lineas[i] = "Directories=" + ",".join(lista)
    texto = "\n".join(lineas) + "\n"
    if f"[{directorio}]" not in texto:
        texto += "\n" + bloque
    idx.write_text(texto, encoding="utf-8")


def main():
    # carpetas azules en los dos temas (sin esto, en modo oscuro salían los iconos de línea en grande)
    for tema in ("Aurora", "AuroraOscuro"):
        d = ICONOS / tema / "scalable" / "places"
        d.mkdir(parents=True, exist_ok=True)
        for nombre, glifo in CARPETAS.items():
            (d / f"{nombre}.svg").write_text(carpeta(glifo), encoding="utf-8")
        asegurar_directorio(tema, "scalable/places",
                            "[scalable/places]\nSize=64\nMinSize=25\nMaxSize=1024\nContext=Places\nType=Scalable\n")
        dm = ICONOS / tema / "scalable" / "mimetypes"
        dm.mkdir(parents=True, exist_ok=True)
        for nombre, (etiqueta, color) in DOCUMENTOS.items():
            (dm / f"{nombre}.svg").write_text(documento(etiqueta, color), encoding="utf-8")
        asegurar_directorio(tema, "scalable/mimetypes",
                            "[scalable/mimetypes]\nSize=64\nMinSize=16\nMaxSize=1024\nContext=MimeTypes\nType=Scalable\n")
    for tema, color in (("Aurora", "#16152b"), ("AuroraOscuro", "#efeffb")):
        dl = ICONOS / tema / "lineas" / "places"
        dl.mkdir(parents=True, exist_ok=True)
        for nombre, glifo in LINEAS.items():
            (dl / f"{nombre}.svg").write_text(linea(glifo, color), encoding="utf-8")
        for nombre, (glifo, tono) in LUGARES.items():
            (dl / f"{nombre}.svg").write_text(linea_color(glifo, tono), encoding="utf-8")
        asegurar_directorio(tema, "lineas/places",
                            "[lineas/places]\nSize=16\nMinSize=16\nMaxSize=24\nContext=Places\nType=Scalable\n")
        # lo mismo para pantallas a doble escala (si no, a 2x saldría la carpeta grande en pequeño)
        d2 = ICONOS / tema / "lineas@2x" / "places"
        d2.mkdir(parents=True, exist_ok=True)
        for nombre, glifo in LINEAS.items():
            (d2 / f"{nombre}.svg").write_text(linea(glifo, color), encoding="utf-8")
        for nombre, (glifo, tono) in LUGARES.items():
            (d2 / f"{nombre}.svg").write_text(linea_color(glifo, tono), encoding="utf-8")
        asegurar_directorio(tema, "lineas@2x/places",
                            "[lineas@2x/places]\nSize=16\nScale=2\nMinSize=16\nMaxSize=24\nContext=Places\nType=Scalable\n")
        # acciones de los menús (16-32 px)
        for sub, escala in (("lineas/actions", ""), ("lineas@2x/actions", "Scale=2\n")):
            da = ICONOS / tema / sub
            da.mkdir(parents=True, exist_ok=True)
            for nombre, glifo in ACCIONES.items():
                (da / f"{nombre}.svg").write_text(linea(glifo, color), encoding="utf-8")
            asegurar_directorio(tema, sub,
                                f"[{sub}]\nSize=16\n{escala}MinSize=16\nMaxSize=32\nContext=Actions\nType=Scalable\n")
        # bandeja: solo a tamaño de barra (16-24 px); en el dock y el lanzador siguen los iconos de color.
        # Va la primera de la lista para ganar a scalable/apps en esos tamaños.
        for sub, escala in (("bandeja", ""), ("bandeja@2x", "Scale=2\n")):
            db = ICONOS / tema / sub / "status"
            db.mkdir(parents=True, exist_ok=True)
            for nombre, glifo in BANDEJA.items():
                (db / f"{nombre}.svg").write_text(linea(glifo, color), encoding="utf-8")
            asegurar_directorio(tema, f"{sub}/status",
                                f"[{sub}/status]\nSize=22\n{escala}MinSize=16\nMaxSize=24\nContext=Status\nType=Scalable\n",
                                primero=True)
    print("carpetas:", len(CARPETAS), "· documentos:", len(DOCUMENTOS), "· iconos de línea:", len(LINEAS), "· lugares:", len(LUGARES), "· bandeja:", len(BANDEJA), "· acciones:", len(ACCIONES))


if __name__ == "__main__":
    main()
