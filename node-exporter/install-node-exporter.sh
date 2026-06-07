#!/bin/bash
set -e

# ==============================================================================
# Instalação do Prometheus Node Exporter (binário + systemd)
#
# O que faz:
#   1. Baixa o binário do Node Exporter (versão fixa) do GitHub oficial
#   2. Valida o checksum SHA256 (garante que o download não foi adulterado)
#   3. Instala o binário em /usr/local/bin
#   4. Cria um usuário de serviço dedicado (sem shell, sem privilégios)
#   5. Cria e habilita o serviço systemd (sobe no boot, reinicia se cair)
#
# Uso:  sudo ./install-node-exporter.sh
# ==============================================================================

# --- Configuração (versão fixada, nunca 'latest') ---
VERSION="1.11.1"
ARCH="linux-amd64"
SHA256="9f5ea48e5bc7b656f8a91a32e7d7deb89f70f73dabd0d974418aca15f37d6810"  # node_exporter-1.11.1.linux-amd64.tar.gz
USER_NAME="node_exporter"
BINARY_PATH="/usr/local/bin/node_exporter"
SERVICE_PATH="/etc/systemd/system/node_exporter.service"

TARBALL="node_exporter-${VERSION}.${ARCH}.tar.gz"
DOWNLOAD_URL="https://github.com/prometheus/node_exporter/releases/download/v${VERSION}/${TARBALL}"

echo ">>> Instalando Node Exporter v${VERSION}"

# --- 1. Baixar numa pasta temporária ---
TMP_DIR=$(mktemp -d)
cd "${TMP_DIR}"
echo ">>> Baixando de ${DOWNLOAD_URL}"
wget -q "${DOWNLOAD_URL}"

# --- 2. Validar checksum ---
echo ">>> Validando checksum SHA256"
echo "${SHA256}  ${TARBALL}" | sha256sum -c - || {
  echo "ERRO: checksum nao confere. Abortando."
  rm -rf "${TMP_DIR}"
  exit 1
}

# --- 3. Extrair e instalar o binário ---
echo ">>> Extraindo e instalando o binario em ${BINARY_PATH}"
tar xzf "${TARBALL}"
cp "node_exporter-${VERSION}.${ARCH}/node_exporter" "${BINARY_PATH}"
chmod +x "${BINARY_PATH}"

# --- 4. Criar usuario de servico dedicado (sem shell, sem login) ---
echo ">>> Criando usuario de servico '${USER_NAME}'"
if ! id "${USER_NAME}" >/dev/null 2>&1; then
  useradd --no-create-home --shell /usr/sbin/nologin "${USER_NAME}"
else
  echo "    usuario ja existe, pulando"
fi
chown "${USER_NAME}:${USER_NAME}" "${BINARY_PATH}"

# --- 5. Criar a unit do systemd ---
echo ">>> Criando servico systemd em ${SERVICE_PATH}"
cat > "${SERVICE_PATH}" << 'UNIT'
[Unit]
Description=Prometheus Node Exporter
Wants=network-online.target
After=network-online.target

[Service]
User=node_exporter
Group=node_exporter
Type=simple
ExecStart=/usr/local/bin/node_exporter
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
UNIT

# --- 6. Habilitar e iniciar ---
echo ">>> Habilitando e iniciando o servico"
systemctl daemon-reload
systemctl enable node_exporter
systemctl restart node_exporter

# --- Limpeza ---
cd /
rm -rf "${TMP_DIR}"

echo ">>> Instalacao concluida."
echo ">>> Status:"
systemctl status node_exporter --no-pager --lines=5
