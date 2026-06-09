# Plano de Migração: GCP → AWS EKS
**Observatório de Dados da Primeira Infância**
**Data:** 21 de maio de 2026
**Ticket:** INSPCINCO-110

---

## 1. Motivação

O ambiente atual roda em uma VM única no GCP com Docker Compose. A migração para AWS EKS visa:

- **Escalabilidade horizontal** via Kubernetes HPA
- **Backups gerenciados** pelo RDS (retenção configurável, point-in-time recovery)
- **Alta disponibilidade** com opção de Multi-AZ no RDS
- **Padronização corporativa CPqD** com AWS como provedor de nuvem
- **Observabilidade** com CloudWatch, RDS Performance Insights
- **Redução de risco operacional** (banco gerenciado, updates automáticos)

---

## 2. Ambiente Atual (GCP)

| Item | Valor |
|------|-------|
| Plataforma | GCP GCE (VM única) |
| vCPUs | 8 |
| RAM | 32 GB |
| Disco | 29 GB (90% ocupado ⚠️) |
| IP | 104.196.10.225 |
| App | pi_app (Next.js 15, porta 3000) |
| DB | pi_postgres (PostgreSQL 17, **4.3 GB**) |
| Cache | pi_redis (Redis 7, mas app usa node-cache em memória) |
| ETL | 20 scripts Python em `/data/pi/PI/etl/` |
| Proxy | nginx (porta 80 → 3000) |

### Tabelas maiores (referência de sizing)

| Tabela | Tamanho |
|--------|---------|
| nutricao.sisvan_municipio_ano | ~1.8 GB |
| saude.nascido_vivo | ~1.09 GB |
| saude.internacao | ~725 MB |
| Demais tabelas (45) | ~700 MB |
| **Total** | **~4.3 GB** |

---

## 3. Arquitetura AWS de Destino

```
Internet
    │
    ▼
┌─────────────────────────────────────────────────────────┐
│  AWS us-east-1                                          │
│                                                         │
│  ┌─────────────┐    ┌──────────────────────────────┐   │
│  │   Route 53  │    │   VPC  10.0.0.0/16           │   │
│  │  (opcional) │    │                              │   │
│  └──────┬──────┘    │  Public Subnets              │   │
│         │           │  ┌──────────────────────┐    │   │
│         ▼           │  │  Application Load    │    │   │
│  ┌─────────────┐    │  │  Balancer (ALB)      │    │   │
│  │  ACM (TLS)  │───▶│  │  porta 80 / 443      │    │   │
│  └─────────────┘    │  └──────────┬───────────┘    │   │
│                     │             │                │   │
│                     │  Private Subnets             │   │
│                     │  ┌──────────▼───────────┐    │   │
│                     │  │  EKS Node Group       │    │   │
│                     │  │  t3.medium ×2–4       │    │   │
│                     │  │                       │    │   │
│                     │  │  ┌─────────────────┐  │    │   │
│                     │  │  │  pi-app pods    │  │    │   │
│                     │  │  │  (Next.js 15)   │  │    │   │
│                     │  │  │  replicas: 2–6  │  │    │   │
│                     │  │  └────────┬────────┘  │    │   │
│                     │  │           │            │    │   │
│                     │  │  ┌────────▼────────┐  │    │   │
│                     │  │  │  etl-monitor    │  │    │   │
│                     │  │  │  (CronJob K8s)  │  │    │   │
│                     │  │  └─────────────────┘  │    │   │
│                     │  └──────────┬────────────┘    │   │
│                     │             │                │   │
│                     │  ┌──────────▼───────────┐    │   │
│                     │  │  RDS PostgreSQL 17    │    │   │
│                     │  │  db.t3.medium         │    │   │
│                     │  │  100 GB gp3           │    │   │
│                     │  └──────────────────────┘    │   │
│                     │                              │   │
│                     │  ┌──────────────────────┐    │   │
│                     │  │  ElastiCache Redis 7  │    │   │
│                     │  │  cache.t3.micro       │    │   │
│                     │  └──────────────────────┘    │   │
│                     └──────────────────────────────┘   │
│                                                         │
│  ECR (pi-app, pi-etl)     S3 (backups, tf-state)        │
└─────────────────────────────────────────────────────────┘
```

---

## 4. Sizing AWS

| Componente | Tipo | Custo estimado (mês) |
|-----------|------|----------------------|
| EKS Control Plane | — | ~$73 |
| EKS Nodes (t3.medium ×2) | On-Demand | ~$60 |
| RDS db.t3.medium (100 GB gp3) | Single-AZ | ~$80 |
| ElastiCache cache.t3.micro | — | ~$15 |
| NAT Gateway | — | ~$35 |
| ALB | — | ~$20 |
| ECR, S3, CloudWatch, transferência | — | ~$10 |
| **Total estimado** | | **~$293/mês** |

> Para produção com HA: ativar Multi-AZ no RDS (+$80/mês) e usar t3.large nos nodes (+$60/mês).

---

## 5. Pré-requisitos

### Ferramentas necessárias (na máquina de deploy)

```bash
# Verificar instalação
aws --version          # >= 2.0
terraform version      # >= 1.6
kubectl version        # >= 1.28
helm version           # >= 3.12
docker --version       # >= 24.0
psql --version         # >= 14
pg_restore --version
```

### Permissões AWS necessárias

O usuário/role IAM deve ter permissão para:
- EC2, VPC, EKS, RDS, ElastiCache, ECR, S3, DynamoDB, IAM, CloudWatch

### Variáveis de ambiente

```bash
export AWS_ACCOUNT_ID="<sua-account-id>"
export AWS_REGION="us-east-1"
export AWS_ACCESS_KEY_ID="..."
export AWS_SECRET_ACCESS_KEY="..."
export RDS_PASSWORD="<senha-forte-minimo-16-chars>"
export S3_BUCKET="pi-backups-cpqd"
export TF_STATE_BUCKET="pi-tfstate-cpqd"
```

---

## 6. Estrutura de Arquivos

```
infra/
├── terraform/
│   ├── main.tf              # Provider AWS, backend S3
│   ├── variables.tf         # Variáveis com defaults
│   ├── outputs.tf           # Outputs (endpoints, IDs)
│   ├── vpc.tf               # VPC, subnets, IGW, NAT
│   ├── eks.tf               # EKS cluster + node group + IRSA
│   ├── rds.tf               # RDS PostgreSQL 17
│   ├── elasticache.tf       # ElastiCache Redis 7
│   ├── ecr.tf               # ECR (pi-app, pi-etl)
│   └── security_groups.tf   # SGs (ALB, EKS nodes, RDS, Redis)
├── helm/pi-app/
│   ├── Chart.yaml
│   ├── values.yaml          # Configurações (preencher hosts antes do deploy)
│   └── templates/
│       ├── deployment.yaml  # 2 réplicas, liveness/readiness
│       ├── service.yaml     # ClusterIP porta 80→3000
│       ├── ingress.yaml     # ALB Ingress Controller
│       ├── configmap.yaml   # Vars não-sensíveis
│       ├── secret.yaml      # Senha DB, DATABASE_URL
│       └── hpa.yaml         # HPA min 2, max 6, CPU 70%
├── k8s/
│   ├── namespace.yaml       # Namespace 'pi'
│   └── etl-cronjob.yaml     # Monitor ETL como CronJob (*/5 *)
└── scripts/
    ├── backup_db.sh         # pg_dump do container → S3
    ├── restore_rds.sh       # S3 → pg_restore no RDS
    └── migrate.sh           # Orchestrador completo (fases 0-6)
```

---

## 7. Fases de Migração

### Fase 0 — Preparação (1-2 dias antes)

- [ ] Instalar ferramentas listadas na seção 5
- [ ] Criar conta AWS e configurar credenciais
- [ ] Definir senha forte para o RDS (`RDS_PASSWORD`)
- [ ] Baixar e revisar `alb_controller_policy.json` da AWS:
  ```bash
  curl -o infra/terraform/alb_controller_policy.json \
    https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/v2.8.0/docs/install/iam_policy.json
  ```
- [ ] Comunicar downtime às partes interessadas
- [ ] Testar conectividade com APIs externas (PNI, BPC, SISVAN) — ETL continuará no AWS

### Fase 1 — Backup (durante o downtime)

```bash
# Parar a aplicação (evitar escritas durante backup)
docker stop pi_app

# Executar backup
bash infra/scripts/backup_db.sh pi-backups-cpqd pi_postgres
```

Duração estimada: ~15-20 minutos (4.3 GB).

### Fase 2 — Build e Push da imagem

```bash
# Criar repositório ECR manualmente ou aguardar Fase 3
aws ecr create-repository --repository-name pi-app --region us-east-1

# Login e build
aws ecr get-login-password --region us-east-1 \
  | docker login --username AWS --password-stdin \
    ${AWS_ACCOUNT_ID}.dkr.ecr.us-east-1.amazonaws.com

docker build -t pi-app ./app
docker tag pi-app:latest \
  ${AWS_ACCOUNT_ID}.dkr.ecr.us-east-1.amazonaws.com/pi-app:latest
docker push \
  ${AWS_ACCOUNT_ID}.dkr.ecr.us-east-1.amazonaws.com/pi-app:latest
```

Duração estimada: ~5-10 minutos.

### Fase 3 — Infraestrutura Terraform

```bash
cd infra/terraform

# Inicializar backend S3
terraform init \
  -backend-config="bucket=${TF_STATE_BUCKET}" \
  -backend-config="region=us-east-1"

# Revisar o que será criado
terraform plan -var="rds_password=${RDS_PASSWORD}"

# Criar infraestrutura
terraform apply -var="rds_password=${RDS_PASSWORD}"
```

Duração estimada: ~15-20 minutos (EKS demora mais).

### Fase 4 — Restore no RDS

```bash
# Obter endpoint do RDS
RDS_HOST=$(cd infra/terraform && terraform output -raw rds_host)

# Restaurar banco
RDS_HOST="$RDS_HOST" bash infra/scripts/restore_rds.sh \
  "pi/backups/<arquivo-de-backup>.dump" \
  "$RDS_HOST" \
  "pi-backups-cpqd"
```

Duração estimada: ~20-30 minutos (depende do I/O do RDS).

### Fase 5 — Deploy no EKS

```bash
# Configurar kubectl
aws eks update-kubeconfig --region us-east-1 --name pi-cluster

# Obter outputs do Terraform
RDS_HOST=$(cd infra/terraform && terraform output -raw rds_host)
REDIS_HOST=$(cd infra/terraform && terraform output -raw redis_endpoint)
ECR_URL=$(cd infra/terraform && terraform output -raw ecr_repository_url)

# Criar namespace
kubectl apply -f infra/k8s/namespace.yaml

# Instalar aws-load-balancer-controller
helm repo add eks https://aws.github.io/eks-charts
helm repo update
helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=pi-cluster \
  --set serviceAccount.create=true \
  --set serviceAccount.name=aws-load-balancer-controller

# Deploy da aplicação
helm upgrade --install pi-app infra/helm/pi-app \
  --namespace pi \
  --set image.repository="${ECR_URL}" \
  --set image.tag="latest" \
  --set config.POSTGRES_HOST="${RDS_HOST}" \
  --set config.REDIS_HOST="${REDIS_HOST}" \
  --set secret.POSTGRES_PASSWORD="${RDS_PASSWORD}" \
  --set "secret.DATABASE_URL=postgresql://pi_user:${RDS_PASSWORD}@${RDS_HOST}:5432/primeira_infancia" \
  --wait --timeout 10m

# ETL CronJob (preencher imagem pi-etl antes)
kubectl apply -f infra/k8s/etl-cronjob.yaml
```

### Fase 6 — Smoke Tests e Cutover

```bash
# Obter URL do ALB
kubectl get ingress pi-app -n pi

# Testar health endpoint
curl http://<ALB_URL>/api/health

# Testar página principal
curl -I http://<ALB_URL>/

# Verificar pods
kubectl get pods -n pi

# Verificar logs
kubectl logs -n pi -l app=pi-app --tail=50
```

**Cutover DNS** (quando tudo validado):
- Atualizar registro DNS / CNAME para apontar para o ALB
- Ou atualizar regra no nginx do GCP para redirecionar para ALB
- Desligar containers GCP após período de observação (48h recomendado)

---

## 8. Rollback

Se algo der errado durante a migração:

1. **Antes do cutover DNS**: Apenas religar o container `pi_app` no GCP — nenhum dado foi perdido
   ```bash
   docker start pi_app
   ```

2. **Após cutover DNS**: Reverter o DNS para o IP GCP e religar pi_app
   ```bash
   docker start pi_app
   # Reverter entrada DNS para 104.196.10.225
   ```

3. **Dados**: O backup em S3 garante recuperação a qualquer momento

---

## 9. Pós-Migração

- [ ] Configurar alarmes CloudWatch (CPU > 80%, memória > 85%, RDS connections)
- [ ] Habilitar Multi-AZ no RDS (zero downtime via modify)
- [ ] Configurar Route 53 + ACM para HTTPS
- [ ] Aumentar disco do GCP ou desligar VM (economia de custo)
- [ ] Atualizar `etl/monitor_apis.sh` para rodar como CronJob K8s
- [ ] Configurar pipeline CI/CD (GitHub Actions / Bitbucket Pipelines → ECR → helm upgrade)
- [ ] Documentar runbook de operação (escalabilidade manual, restore, upgrade)

---

## 10. Script Automatizado

Para executar todas as fases em sequência:

```bash
# Configurar variáveis
export AWS_ACCOUNT_ID="..."
export AWS_REGION="us-east-1"
export RDS_PASSWORD="..."
export S3_BUCKET="pi-backups-cpqd"
export TF_STATE_BUCKET="pi-tfstate-cpqd"

# Executar migração completa
chmod +x infra/scripts/migrate.sh
bash infra/scripts/migrate.sh

# Ou fase a fase:
bash infra/scripts/migrate.sh 0 0   # Pré-checagem
bash infra/scripts/migrate.sh 1 1   # Backup
bash infra/scripts/migrate.sh 2 2   # Build imagem
bash infra/scripts/migrate.sh 3 3   # Terraform
bash infra/scripts/migrate.sh 4 4   # Restore RDS
bash infra/scripts/migrate.sh 5 5   # Deploy EKS
bash infra/scripts/migrate.sh 6 6   # Smoke tests
```

---

## 11. Checklist Final

### Antes da Migração
- [ ] Credenciais AWS configuradas
- [ ] `alb_controller_policy.json` baixado em `infra/terraform/`
- [ ] `RDS_PASSWORD` definido (mínimo 16 chars, alfanumérico)
- [ ] Downtime comunicado
- [ ] Backup manual do GCP realizado (adicional ao script)

### Durante a Migração
- [ ] pi_app parado no GCP (fase 1)
- [ ] Backup S3 confirmado
- [ ] `terraform apply` sem erros críticos
- [ ] Restore RDS validado (`SELECT COUNT(*) FROM geo.municipio` = 5570)
- [ ] Pods rodando (`kubectl get pods -n pi`)
- [ ] `/api/health` retornando HTTP 200

### Após a Migração
- [ ] DNS atualizado
- [ ] HTTPS configurado (ACM + Route 53)
- [ ] Monitoramento ativo (CloudWatch)
- [ ] GCP desligado após 48h de observação
- [ ] Documentação de operação atualizada

---

*Plano elaborado em 21/05/2026 — CPqD / INSP5*
