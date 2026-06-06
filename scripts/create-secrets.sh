#!/bin/bash
set -e

# Cria os secrets necessários para a stack de observabilidade.
# A senha NÃO fica no repositório — é digitada na execução.
#
# Uso:
#   ./scripts/create-secrets.sh

NAMESPACE="observabilidade"

# Pede a senha interativamente (o -s esconde o que é digitado)
read -s -p "Digite a senha do admin do Grafana: " GRAFANA_ADMIN_PASSWORD
echo

# Valida que algo foi digitado
if [ -z "${GRAFANA_ADMIN_PASSWORD}" ]; then
  echo "ERRO: senha vazia. Abortando."
  exit 1
fi

# Confirmação (digitar de novo, pra evitar erro de digitação)
read -s -p "Confirme a senha: " GRAFANA_ADMIN_PASSWORD_CONFIRM
echo

if [ "${GRAFANA_ADMIN_PASSWORD}" != "${GRAFANA_ADMIN_PASSWORD_CONFIRM}" ]; then
  echo "ERRO: as senhas não conferem. Abortando."
  exit 1
fi

# Garante que o namespace existe
kubectl get namespace "${NAMESPACE}" >/dev/null 2>&1 || kubectl create namespace "${NAMESPACE}"

# Cria (ou atualiza) o secret do admin do Grafana
kubectl create secret generic grafana-admin \
  --from-literal=admin-user=admin \
  --from-literal=admin-password="${GRAFANA_ADMIN_PASSWORD}" \
  --namespace="${NAMESPACE}" \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Secret 'grafana-admin' criado/atualizado no namespace '${NAMESPACE}'."