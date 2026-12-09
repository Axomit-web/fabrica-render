# Imagen de render de la fábrica para máquinas GPU de Vast.ai.
# Lleva todo lo que antes se instalaba en cada máquina (~15 min): Chrome, Node, ffmpeg, librerías de GPU
# y las dependencias comunes de los canales (three + puppeteer-core). El código del canal NO va aquí:
# lo envía el VPS en cada encargo, y su node_modules se enlaza a /opt/fabrica/node_modules.
FROM nvidia/cuda:12.4.1-base-ubuntu22.04

# Sin "graphics" el contenedor no recibe las librerías EGL/GL de NVIDIA y Chrome no tiene WebGL.
ENV NVIDIA_DRIVER_CAPABILITIES=all \
    NVIDIA_VISIBLE_DEVICES=all \
    DEBIAN_FRONTEND=noninteractive \
    CHROME_PATH=/usr/local/bin/chrome-fabrica

# libegl1, libgles2 y libgl1 (libglvnd): la imagen nvidia/cuda no las trae y sin ellas ANGLE gl-egl
# no carga el EGL de NVIDIA → «SIN WEBGL» en cualquier driver (prueba de Vast del 09/12/2026).
# libvulkan1: por si algún host necesita CHROME_ANGLE=vulkan. sysstat: mpstat para medir CPU.
# rsync: el VPS sincroniza solo lo que cambia del canal y trae de vuelta qc/ y out/ (trabajos de render_turno, imagen :2).
# Versiones FIJAS de Chrome y ffmpeg: todas las GPU tienen que dar el mismo resultado, porque los arreglos por tramos
# empalman fotogramas nuevos con los de un render anterior. Para cambiarlas, nueva etiqueta de imagen y prueba de igualdad.
ARG CHROME_VERSION=159.0.8154.58-1
ARG FFMPEG_BUILD=autobuild-2026-12-09-12-43/ffmpeg-N-129746-g840e827cc0-linux64-gpl
RUN apt-get update -qq && apt-get install -y -qq --no-install-recommends \
      wget curl gnupg ca-certificates xz-utils python3 python3-numpy fonts-dejavu-core \
      libegl1 libgles2 libgl1 libvulkan1 sysstat procps rsync \
 && wget -q -O /tmp/chrome.deb https://dl.google.com/linux/chrome/deb/pool/main/g/google-chrome-stable/google-chrome-stable_${CHROME_VERSION}_amd64.deb \
 && apt-get install -y -qq /tmp/chrome.deb && rm /tmp/chrome.deb \
 && curl -fsSL https://deb.nodesource.com/setup_24.x | bash - && apt-get install -y -qq nodejs \
 && wget -q -O /tmp/ff.tar.xz https://github.com/FFmpeg-Builds/FFmpeg-Builds/releases/download/${FFMPEG_BUILD}.tar.xz \
 && mkdir -p /opt/ffmpeg && tar -xJf /tmp/ff.tar.xz -C /opt/ffmpeg --strip-components=1 && rm /tmp/ff.tar.xz \
 && ln -sf /opt/ffmpeg/bin/ffmpeg /usr/local/bin/ffmpeg \
 && ln -sf /opt/ffmpeg/bin/ffprobe /usr/local/bin/ffprobe \
 && apt-get clean && rm -rf /var/lib/apt/lists/*

# Dependencias comunes de los canales (mismas versiones que su package-lock.json)
COPY package.json /opt/fabrica/package.json
RUN cd /opt/fabrica && npm install --no-audit --no-fund --omit=dev && npm cache clean --force

# Chrome corre con un usuario normal (no root), como pidió el socio. Aun así, dentro de un contenedor Docker el sandbox de
# Chrome no puede crear sus namespaces (seccomp por defecto: «setuid sandbox: failed to move to new namespaces»), y en Vast
# no controlamos las opciones de docker run. Por eso CHROME_PATH apunta a un lanzador que añade --no-sandbox: no se toca
# el código de los canales y Chrome solo abre páginas locales de la fábrica (127.0.0.1).
COPY chrome-fabrica /usr/local/bin/chrome-fabrica
RUN chmod +x /usr/local/bin/chrome-fabrica
RUN useradd -m -s /bin/bash render && mkdir -p /home/render/trabajo && chown -R render:render /home/render
COPY sonda.mjs /opt/fabrica/sonda.mjs
COPY tramo.sh /opt/fabrica/tramo.sh
RUN chmod +x /opt/fabrica/tramo.sh \
 && google-chrome --version > /opt/fabrica/VERSIONES \
 && node -v >> /opt/fabrica/VERSIONES \
 && ffmpeg -version | head -1 >> /opt/fabrica/VERSIONES \
 && node -e "for (const p of ['three','puppeteer-core']) console.log(p, require('/opt/fabrica/node_modules/' + p + '/package.json').version)" >> /opt/fabrica/VERSIONES
