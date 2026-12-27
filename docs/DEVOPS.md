# Mini-projet DevOps : plateforme de réservation de restaurants sur AWS

**Auteur :** Houssem Eddine Chaouch · **Année :** 2026-2027 · **Branche :** `devops`

## 1. Architecture AWS

```mermaid
flowchart LR
  dev[Développeur] -->|git push| gh[(GitHub)]
  gh --> jk[Jenkins local<br/>build + Trivy]
  jk -->|push image:hash| ecr[(Amazon ECR)]
  client[Client] --> lb[Load Balancer]
  admin[Administrateur] --> lbg[Load Balancer Grafana]
  subgraph vpc[VPC us-east-1, sous-réseaux publics]
    subgraph eks[Cluster EKS restaurant : 2 nœuds t3.medium]
      argo[ArgoCD]
      gw[api-gateway x2]
      us[user-service]
      rs[restaurant-service]
      rv[reservation-service]
      kf[Kafka + Zookeeper]
      prom[Prometheus] --> graf[Grafana]
    end
  end
  lb --> gw
  lbg --> graf
  gw -->|gRPC| us & rs & rv
  rs <--> kf
  rv <--> kf
  gh -->|chart Helm| argo
  argo --> gw
  ecr -->|pull| eks
  prom -.->|/metrics| gw & us & rs & rv
```

## 2. Choix techniques

| Besoin | Solution | Fichiers |
|---|---|---|
| Configuration par variables d'environnement | adresses des services, broker Kafka, ports, `DATA_DIR` | code des services |
| Santé (liveness / readiness) | HTTP `/health` (gateway), gRPC health (services) | `helm/restaurant/templates/services.yaml` |
| Métriques | Prometheus : gateway `:3000/metrics`, services `:9101-9103/metrics` | `*/src/metrics.js` |
| Conteneurs | multi-stage, `node:24-alpine`, utilisateur non-root | `*/Dockerfile`, `docker-compose.yml` |
| CI | Jenkins : build, scan Trivy (échec si CRITICAL), push ECR | `Jenkinsfile` |
| Orchestration | Amazon EKS créé avec eksctl | `infra/` |
| Déploiement | chart Helm, synchronisé par ArgoCD (GitOps) | `helm/`, `argocd/` |
| Supervision | kube-prometheus-stack + tableau de bord applicatif | `monitoring/` |

## 3. Prérequis

- Docker Desktop (avec Kubernetes pour les essais locaux), Git, Helm, kubectl
- Jenkins dans un conteneur ayant accès au moteur Docker
- Compte AWS (ici : AWS Academy Learner Lab, région `us-east-1`)
- AWS CloudShell pour le déploiement (eksctl et Helm installés dans `~/bin`)

## 4. Installation locale

```bash
git clone -b devops https://github.com/HoussemEddineChaouch/restaurant-reservation-platform.git
cd restaurant-reservation-platform
docker compose up -d --build      # API sur http://localhost:3000
docker compose down
```

Sur Kubernetes local, avec des images `<service>:<tag>` déjà construites (indiquer ce tag dans `helm/restaurant/values.yaml`) :

```bash
helm install restaurant helm/restaurant -n restaurant --create-namespace -f helm/restaurant/values-local.yaml
# API sur http://localhost:8088
```

## 5. Intégration continue (Jenkins)

1. Créer un job *Pipeline script from SCM* : ce dépôt, branche `*/devops`, script `Jenkinsfile`.
2. Ajouter les identifiants de type *Secret text* : `aws-access-key-id`, `aws-secret-access-key`, `aws-session-token`. Ils expirent à chaque session du lab et doivent être mis à jour.
3. Lancer le build. Les images sont poussées dans `restaurant/<service>` avec le hash court du commit.
4. Reporter ce tag dans `helm/restaurant/values.yaml` puis pousser : ArgoCD applique le changement.

## 6. Déploiement sur EKS (CloudShell)

```bash
mkdir -p ~/bin && export PATH=$HOME/bin:$PATH
curl -sSL https://github.com/eksctl-io/eksctl/releases/latest/download/eksctl_Linux_amd64.tar.gz | tar xz -C ~/bin
git clone -b devops https://github.com/HoussemEddineChaouch/restaurant-reservation-platform.git
cd restaurant-reservation-platform
bash infra/create-cluster.sh            # 15 à 20 minutes

kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl wait -n argocd --for=condition=Available deployment --all --timeout=300s
kubectl apply -f argocd/application.yaml
kubectl get svc api-gateway -n restaurant   # adresse publique
```

Supervision :

```bash
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | HELM_INSTALL_DIR=$HOME/bin USE_SUDO=false bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts && helm repo update
read -s -p "Mot de passe Grafana : " GPASS; echo
helm install monitoring prometheus-community/kube-prometheus-stack -n monitoring --create-namespace \
  -f monitoring/values.yaml --set grafana.service.type=LoadBalancer --set-string grafana.adminPassword="$GPASS"
kubectl apply -f monitoring/dashboard.yaml
kubectl get svc monitoring-grafana -n monitoring
```

## 7. Tests

```bash
api="http://<adresse-load-balancer>/api"
json="Content-Type: application/json"
get_id() { node -pe "JSON.parse(require('fs').readFileSync(0)).id"; }   # Git Bash : node.exe
USER_ID=$(curl -s -X POST $api/users/register -H "$json" -d '{"name":"Test","email":"test1@mail.com","password":"123456"}' | get_id)
REST_ID=$(curl -s -X POST $api/restaurants -H "$json" -d '{"name":"Dar Test","address":"Tunis","cuisine":"tunisienne"}' | get_id)
TABLE_ID=$(curl -s -X POST $api/restaurants/$REST_ID/tables -H "$json" -d '{"label":"T1","capacity":4}' | get_id)
curl -s -X POST $api/reservations -H "$json" -d "{\"user_id\":\"$USER_ID\",\"restaurant_id\":\"$REST_ID\",\"table_id\":\"$TABLE_ID\",\"date\":\"2027-01-14\",\"party_size\":2}"
```

Résultat attendu : `"status":"confirmed"`. Les logs de `restaurant-service` montrent la réception de l'événement Kafka `reservation.created`.

## 8. Sécurité et coûts

- Aucune clé AWS dans Git : elles sont dans le magasin d'identifiants de Jenkins.
- IAM : réutilisation des rôles EKS fournis par le Learner Lab (la création de rôles n'est pas à la main de l'étudiant).
- Images non-root, scan Trivy bloquant, version de Trivy figée (compromission de mars 2026), requêtes SQL paramétrées.
- AWS Budgets : `devops-project-budget`, 10 USD, alerte par e-mail.
- Pas de NAT Gateway ; ressources supprimées après la démonstration.

## 9. Suppression des ressources

```bash
cd ~/restaurant-reservation-platform
bash infra/delete-cluster.sh
```

Ordre : application ArgoCD, namespaces (ce qui supprime les Load Balancers), puis les piles CloudFormation des nœuds et du cluster (après désactivation de la *termination protection*). CloudShell se ferme après une période sans interaction : relancer alors le script.

Vérification : `aws eks list-clusters` renvoie une liste vide, et aucune instance EC2 n'est en cours d'exécution.
Les dépôts ECR sont conservés ; pour les supprimer : `aws ecr delete-repository --force --repository-name restaurant/<service>`.

## 10. Limites connues

- Données des services sur `emptyDir` : perdues à la suppression d'un pod. Une base managée (RDS, DynamoDB) serait l'évolution naturelle.
- Une seule réplique pour les services à état, Kafka et Zookeeper ; pas d'autoscaling.
- Accès en HTTP (pas de certificat TLS).
- Des vulnérabilités non critiques restent signalées par `npm audit`.

## 11. Captures d'écran

| Pipeline Jenkins | Amazon ECR |
|---|---|
| ![Jenkins](screenshots/01-jenkins-pipeline.png) | ![ECR](screenshots/02-ecr.png) |

### AWS
![Budget](screenshots/03-budget.png)
![Nœuds EKS](screenshots/04-eks-nodes.png)
![Instances EC2](screenshots/05-ec2.png)
![Load Balancers](screenshots/06-load-balancers.png)

### Application et GitOps
![Health](screenshots/07-app-health.png)
![ArgoCD (cluster local)](screenshots/08-argocd.png)

### Grafana (EKS)
![Application](screenshots/09-grafana-app.png)
![Cluster](screenshots/10-grafana-cluster.png)

### Suppression
![Suppression](screenshots/11-deletion.png)
