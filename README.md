# infra-observabilidade

Stack de observabilidade (Prometheus + Grafana) rodando em **k3s**, responsável por
coletar e visualizar métricas do API Gateway **APISIX**.

## Visão geral

```
APISIX (Docker, na borda)  --métricas-->  Prometheus (k3s)  --consulta-->  Grafana (k3s)
        :9091                                coleta/armazena               visualiza
```

- **Prometheus** coleta as métricas expostas pelo plugin `prometheus` do APISIX
  (porta 9091) e as armazena (com persistência em disco).
- **Grafana** lê do Prometheus (datasource provisionado automaticamente) e
  exibe os dashboards.
- Tudo vive no namespace `observabilidade`.

## Pré-requisitos

- **k3s** rodando.
- **kubectl** configurado apontando para o cluster.
- **APISIX** rodando com o plugin `prometheus` habilitado e expondo as métricas
  na porta `9091` (esta é a fonte dos dados).
- Secret `grafana-admin` criado no cluster (ver seção abaixo) — **antes** do deploy.

## Setup (do zero)

A ordem importa: o Deployment do Grafana referencia o secret `grafana-admin`.
Se o secret não existir, o pod do Grafana não sobe. Por isso, **crie o secret antes do deploy**.

### 1. Criar o secret (senha do admin do Grafana)

A senha **não** fica versionada no repositório. Ela é definida na execução do script:

```bash
./scripts/create-secrets.sh
```

O script pede a senha interativamente (com confirmação) e cria o secret
`grafana-admin` no namespace `observabilidade` (criando o namespace se necessário).

### 2. Deploy

O deploy é feito pela esteira de CI/CD: basta um push na branch `main`.

```bash
git push origin main
```

A esteira aplica os manifests na ordem correta (Prometheus primeiro, Grafana depois).

## Estrutura do repositório

```
.
├── namespace.yaml              # Namespace 'observabilidade'
├── scripts/
│   └── create-secrets.sh       # Cria o secret grafana-admin (senha não versionada)
├── prometheus/
│   ├── configmap.yaml          # Config de scrape (inclui o job do APISIX)
│   ├── deployment.yaml         # Deployment do Prometheus (strategy: Recreate)
│   ├── pvc.yaml                # Persistência das métricas (5Gi)
│   └── service.yaml
└── grafana/
    ├── configmap.yaml          # Datasource Prometheus (provisionado)
    ├── deployment.yaml         # Deployment do Grafana
    ├── pvc.yaml                # Persistência de dashboards/config (2Gi)
    └── service.yaml
```

## Acesso ao Grafana

Atualmente o Grafana **não é exposto à internet** — o acesso é feito via
`port-forward` + túnel SSH:

```bash
# No host do cluster (ou onde o kubectl alcança o cluster):
kubectl port-forward -n observabilidade svc/grafana 3000:3000

# Em outra máquina, túnel SSH até o host:
ssh -L 3000:localhost:3000 usuario@host
```

Depois, acesse `http://localhost:3000` (usuário `admin`, senha definida no script).

> **Nota:** no futuro, o acesso poderá ser exposto via domínio
> (ex: `grafana.<dominio>`) com proteção na borda (autenticação adicional),
> caso seja necessário acesso pela internet.

## Notas técnicas

- **Prometheus usa `strategy: Recreate`** no Deployment. Isso é necessário porque
  o volume de dados é `ReadWriteOnce` (apenas um pod pode montá-lo por vez); com
  `RollingUpdate`, o pod novo conflitaria com o antigo pelo lock do volume.
- **O scrape do APISIX** aponta para o IP do gateway do k3s (`10.42.0.1:9091`),
  que representa o host onde o APISIX (Docker) expõe as métricas. Esse IP é estável
  no setup single-node atual, mas dependeria de revisão caso o k3s fosse reinstalado
  com configuração de rede diferente.