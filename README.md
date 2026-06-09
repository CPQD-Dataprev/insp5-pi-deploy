# Observatório de Dados da Primeira Infância

**Plataforma de monitoramento de indicadores sociais para crianças de 0 a 6 anos nos 5.570 municípios brasileiros.**

| Componente | Tecnologia | Porta | Status |
|------------|-----------|-------|--------|
| Backend / API | Next.js 15 + TypeScript | 3000 | ✅ |
| Frontend alternativo | React 18 + Vite | 3002 | ✅ |
| Banco de Dados | PostgreSQL 17 | 5432 | ✅ |
| Cache | Redis 7 | 6380 | ✅ |
| Chat IA | MCP + AWS Bedrock | 3001 | ✅ |

**Responsável:** CPqD — Centro de Pesquisa e Desenvolvimento em Telecomunicações
**Cliente:** Ministério da Gestão e da Inovação em Serviços Públicos (MGI)
**Programa:** Política Nacional Integrada da Primeira Infância (PNIPI)

---

## Pré-requisitos

- Docker 24+ e Docker Compose 2.20+
- Kubernetes 1.27+ e kubectl (para deploy k8s)
- Acesso ao registry: `container-register.cpqd.com.br`
- Credenciais AWS Bedrock (para o Chat IA)

---

## Deploy com Docker Compose (padrão)

### 1. Configurar variáveis de ambiente

```bash
cp .env.example .env
# Editar .env com as senhas e credenciais reais
nano .env
```

### 2. Autenticar no registry CPQD

```bash
docker login container-register.cpqd.com.br
# Usuário: hudsonrj28
```

### 3. Subir os containers

```bash
docker compose up -d
```

### 4. Verificar saúde

```bash
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
curl http://localhost:3000/api/health
```

### 5. Restaurar o banco de dados

Baixe o dump do [GitHub Release](https://github.com/CPQD-Dataprev/insp5-primeira-infancia/releases/latest):

```bash
wget -O primeira_infancia.dump \
  https://github.com/CPQD-Dataprev/insp5-primeira-infancia/releases/download/v1.0/primeira_infancia.dump

bash scripts/restore-db.sh primeira_infancia.dump
```

**Ou** aplique as migrations do zero (sem dados históricos):

```bash
docker exec pi_postgres psql -U pi_user -d primeira_infancia \
  -f /db/migrations/V000__init.sql
# ... continuar V001 até V020
```

---

## Deploy com Alta Disponibilidade (Docker Compose HA)

```bash
docker compose -f docker-compose.yml -f docker-compose.ha.yml up -d

# Escalar manualmente:
docker compose scale app=3 frontend-new=3
```

### Configurar certificados TLS (nginx)

```bash
mkdir nginx/ssl
# Copiar certificado e chave:
cp seu_certificado.crt nginx/ssl/server.crt
cp sua_chave.key nginx/ssl/server.key
```

---

## Deploy com Kubernetes

### 1. Preparar secrets

```bash
cp kubernetes/secrets.yaml.example kubernetes/secrets.yaml
# Editar com valores reais
nano kubernetes/secrets.yaml
kubectl apply -f kubernetes/secrets.yaml
```

### 2. Criar pull secret para o registry

```bash
kubectl create secret docker-registry cpqd-registry-secret \
  --docker-server=container-register.cpqd.com.br \
  --docker-username=hudsonrj28 \
  --docker-password=SUA_SENHA \
  --namespace=primeira-infancia
```

### 3. Deploy completo

```bash
bash scripts/deploy-k8s.sh

# Ou via kustomize:
kubectl apply -k kubernetes/
```

### 4. Monitorar

```bash
kubectl get pods -n primeira-infancia -w
kubectl logs -f deployment/pi-app -n primeira-infancia
```

### 5. Scaling manual

```bash
kubectl scale deployment pi-app --replicas=4 -n primeira-infancia
kubectl scale deployment pi-frontend-new --replicas=3 -n primeira-infancia
```

---

## Imagens Docker

| Imagem | Tamanho |
|--------|---------|
| `container-register.cpqd.com.br/insp5/pi-app:latest` | ~218 MB |
| `container-register.cpqd.com.br/insp5/pi-frontend-new:latest` | ~67 MB |
| `container-register.cpqd.com.br/insp5/pi-mcp-postgres:latest` | ~145 MB |

### Publicar novas versões no registry

```bash
export REGISTRY_USER=hudsonrj28
export TAG=v1.1
bash scripts/push-images.sh
```

---

## Banco de Dados

### Schemas

| Schema | Conteúdo |
|--------|----------|
| `geo` | 5.570 municípios, 27 UFs, 5 regiões |
| `saude` | SINASC, SIM, SIH, PNI — saúde materno-infantil |
| `educacao` | Censo Escolar — matrículas creche e pré-escola |
| `violencia` | SINAN VIVA, Disque 100 |
| `protecao_social` | Bolsa Família (NBF), BPC |
| `nutricao` | SISVAN |
| `indicadores` | Views materializadas com denominadores populacionais |

### Backup

```bash
PG=$(docker ps --filter name=pi_postgres --format "{{.Names}}" | head -1)
DATE=$(date +%Y%m%d_%H%M)
docker exec $PG pg_dump -U pi_user -d primeira_infancia \
  --format=custom --compress=9 --no-owner --no-acl \
  -f /tmp/backup_${DATE}.dump
docker cp $PG:/tmp/backup_${DATE}.dump ./backup_${DATE}.dump
```

---

## Estrutura do Repositório

```
.
├── docker-compose.yml          # Deploy padrão (registry images)
├── docker-compose.ha.yml       # Overlay de Alta Disponibilidade
├── .env.example                # Template de variáveis de ambiente
├── nginx/
│   └── nginx.conf              # Load balancer config (modo HA)
├── kubernetes/
│   ├── namespace.yaml
│   ├── configmap.yaml
│   ├── secrets.yaml.example
│   ├── postgres/               # StatefulSet + Service + PVC
│   ├── redis/                  # Deployment + Service
│   ├── app/                    # Deployment + Service + HPA
│   ├── frontend-new/           # Deployment + Service + HPA
│   ├── mcp-postgres/           # Deployment + Service
│   ├── ingress.yaml
│   └── kustomization.yaml
├── db/
│   └── migrations/             # 21 scripts SQL (V000–V020)
├── scripts/
│   ├── push-images.sh          # Tag e push para registry CPQD
│   ├── restore-db.sh           # Restaurar dump PostgreSQL
│   └── deploy-k8s.sh           # Deploy automatizado K8s
└── docs/
    ├── DIAGRAMA_ARQUITETURA.md
    ├── DOCUMENTACAO_PRINCIPAL.md
    ├── DOCUMENTACAO_INDICADORES.md
    ├── CATALOGO_DADOS_E_INDICADORES.md
    ├── MODELAGEM_BANCO.md
    ├── ETL_PIPELINE.md
    ├── KUBERNETES.md
    ├── ALTA_DISPONIBILIDADE.md
    └── PLANO_MIGRACAO_AWS.md
```

---

## Health Checks

```bash
# API Backend
curl http://localhost:3000/api/health

# PostgreSQL
docker exec pi_postgres pg_isready -U pi_user -d primeira_infancia

# Redis
docker exec pi_redis redis-cli ping

# Frontend alternativo
curl http://localhost:3002/
```

---

## Suporte

**CPqD — Centro de Pesquisa e Desenvolvimento em Telecomunicações**
Ministério da Gestão e da Inovação em Serviços Públicos (MGI)
Política Nacional Integrada da Primeira Infância (PNIPI)
Junho 2026
