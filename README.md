# Projet fil rouge DevOps — Guide complet de déploiement

Ce dépôt permet de déployer :

- une application vitrine **Flask / ic-webapp** sur le port `8080`;
- **Odoo + PostgreSQL** sur le port `8069`;
- **pgAdmin** sur le port `5050`;
- un pipeline **Jenkins + Ansible**;
- les applications sur **Kubernetes / Minikube**.

## 1. Choisir un parcours

| Parcours | Quand l'utiliser | Services lancés |
|---|---|---|
| **Local Docker** | Test rapide sur Windows | Webapp, Odoo, PostgreSQL, pgAdmin |
| **Local Vagrant** | Reproduire exactement le TP avec 3 VM | Jenkins, app, Odoo, pgAdmin |
| **Serveur distant** | AWS EC2, VPS Linux ou serveur dédié | Docker Compose ou CI/CD |
| **Kubernetes** | Minikube local ou AKS/EKS | PostgreSQL, Odoo, pgAdmin |
| **Heroku** | Héberger principalement la webapp Flask | Webapp seule recommandée |

> Ne mets jamais `localhost` dans `releases.txt` si l'application doit être ouverte depuis un autre ordinateur. `localhost` désigne toujours la machine du navigateur.

## 2. Configuration principale

La configuration se trouve dans `releases.txt` :

```text
ODOO_URL http://192.168.56.12:8069
PGADMIN_URL http://192.168.56.11:5050
VERSION 1.1
```

- `ODOO_URL` : adresse publique ou privée réellement utilisable pour ouvrir Odoo;
- `PGADMIN_URL` : adresse réellement utilisable pour ouvrir pgAdmin;
- `VERSION` : version/tag de l'image Docker.

Exemples :

```text
# Docker Compose sur le même poste Windows
ODOO_URL http://localhost:8069
PGADMIN_URL http://localhost:5050
VERSION 1.1
```

```text
# VM Vagrant
ODOO_URL http://192.168.56.12:8069
PGADMIN_URL http://192.168.56.11:5050
VERSION 1.1
```

```text
# Serveur cloud ou VPS
ODOO_URL http://<IP-PUBLIQUE-ODOO>:8069
PGADMIN_URL http://<IP-PUBLIQUE-APP>:5050
VERSION 1.1
```

> Si le serveur utilise HTTPS et un nom DNS, remplace les URLs HTTP par `https://...`.


### Capture recommandée

![Configuration releases](images/releases.jpeg)

> `releases.txt` avec les URLs correspondant au mode choisi.

Chemin conseillé : `docs/captures/01-releases-local.png`.

## 3. Prérequis

### Windows / local

- Git;
- Docker Desktop avec le moteur actif;
- Docker Compose v2;
- PowerShell;
- Vagrant + VirtualBox uniquement pour le parcours à trois VM;
- kubectl + Minikube uniquement pour Kubernetes.

Vérifications dans PowerShell :

```powershell
cd "C:\Users\Administrateur\Documents\tp_vagrant_docker\projet-fils-rouge"
git status
docker version
docker compose version
```

### Serveur distant

- VM Linux Ubuntu ou Debian;
- utilisateur SSH avec droits `sudo`;
- Docker et Docker Compose;
- ports ouverts dans le pare-feu uniquement si nécessaire;
- clés SSH et mots de passe stockés dans Jenkins Credentials ou un gestionnaire de secrets.

## 4. Déploiement local — Docker uniquement

### Étape 4.1 — Construire l'image de la webapp

Depuis la racine du projet :

```powershell
cd "C:\Users\Administrateur\Documents\tp_vagrant_docker\projet-fils-rouge"
$VERSION = (Get-Content releases.txt | Select-String '^VERSION ').ToString().Split()[1]
docker build -t "ic-webapp:$VERSION" .
docker images ic-webapp
```

Exemple attendu : une image `ic-webapp:1.1` apparaît dans la liste.

### Capture recommandée

![Construction de l'image Docker](images/projet-fil-rouge/3.PNG)

> Résultat du build Docker et visibilité de l'image dans Docker Desktop ou `docker images`.

### Étape 4.2 — Lancer la webapp

```powershell
docker run --detach --name test-ic-webapp --publish 8080:8080 "ic-webapp:$VERSION"
docker ps --filter "name=test-ic-webapp"
Invoke-WebRequest -UseBasicParsing http://localhost:8080/ | Select-Object StatusCode
```

Ouvre ensuite :

```text
http://localhost:8080
```

Pour afficher les logs ou arrêter :

```powershell
docker logs test-ic-webapp
docker stop test-ic-webapp
docker rm test-ic-webapp
```

### Capture recommandée

> **[CAPTURE 3]** — Page `http://localhost:8080` et résultat de `docker ps`.

![Webapp Flask locale](images/projet-fil-rouge/acceuil%202.PNG)

Chemin source GitHub : `images/projet-fil-rouge/acceuil 2.PNG`.

Chemin conseillé : `docs/captures/03-webapp-local.png`.

### Étape 4.3 — Lancer Odoo + PostgreSQL

```powershell
docker compose -p odoo-local -f docker-compose.odoo.yml up -d
docker compose -p odoo-local -f docker-compose.odoo.yml ps
docker compose -p odoo-local -f docker-compose.odoo.yml logs --tail=50
```

Ouvre :

```text
http://localhost:8069
```

Attends que PostgreSQL et Odoo soient démarrés avant la première ouverture.

### Capture recommandée

> **[CAPTURE 4]** — `docker compose ps` pour Odoo/PostgreSQL et page locale de Odoo.

![Odoo local](images/projet-fil-rouge/odoo.PNG)

Chemin source GitHub : `images/projet-fil-rouge/odoo.PNG`.

### Étape 4.4 — Lancer pgAdmin

Odoo doit déjà avoir créé le réseau Docker `odoo_net` :

```powershell
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml up -d
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml ps
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml logs --tail=50
```

Ouvre :

```text
http://localhost:5050
```

Identifiants du laboratoire :

```text
Email : admin@local
Mot de passe : admin
```

### Capture recommandée

> **[CAPTURE 5]** — Page de connexion pgAdmin et conteneur actif. Masque tout mot de passe visible.

![pgAdmin Compose](images/projet-fil-rouge/05-pgadmin-compose.png.PNG)

Chemin source GitHub : `images/projet-fil-rouge/05-pgadmin-compose.png.PNG`.

### Étape 4.5 — Arrêter les services locaux

Conserve les données :

```powershell
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml down
docker compose -p odoo-local -f docker-compose.odoo.yml down
```

Supprimer les données seulement pour repartir de zéro :

```powershell
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml down -v
docker compose -p odoo-local -f docker-compose.odoo.yml down -v
```

## 5. Déploiement sur AWS EC2 ou un serveur Linux

### Étape 5.1 — Préparer une machine

Exemple Ubuntu sur AWS EC2, une VPS ou un serveur dédié :

```bash
sudo apt update
sudo apt install -y git docker.io docker-compose-v2
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"
exit
```

Reconnecte-toi en SSH, puis vérifie :

```bash
docker version
docker compose version
git --version
```

Sur AWS EC2, autorise uniquement les ports nécessaires dans le Security Group :

| Port | Service |
|---|---|
| `22` | SSH, depuis ton IP uniquement |
| `8080` | Webapp |
| `8069` | Odoo |
| `5050` | pgAdmin, recommande HTTPS ou VPN |
| `80/443` | Reverse proxy HTTPS |

### Étape 5.2 — Télécharger le projet

```bash
git clone https://github.com/kadybah199-devops/projet-fils-rouge.git
cd projet-fils-rouge
nano releases.txt
```

Remplace les adresses locales par l'IP publique ou le DNS de ta machine :

```text
ODOO_URL http://<DNS-OU-IP-SERVEUR>:8069
PGADMIN_URL http://<DNS-OU-IP-SERVEUR>:5050
VERSION 1.1
```

### Étape 5.3 — Publier puis lancer la webapp

Depuis ton poste local :

```powershell
docker login
docker build -t <DOCKERHUB_USER>/ic-webapp:1.1 .
docker push <DOCKERHUB_USER>/ic-webapp:1.1
```

Sur le serveur :

```bash
docker pull <DOCKERHUB_USER>/ic-webapp:1.1
docker run -d --name ic-webapp --restart unless-stopped -p 8080:8080 \
  -e ODOO_URL="http://<DNS-OU-IP-SERVEUR>:8069" \
  -e PGADMIN_URL="http://<DNS-OU-IP-SERVEUR>:5050" \
  <DOCKERHUB_USER>/ic-webapp:1.1

curl -fsS http://localhost:8080/
docker ps
```

Application : `http://<IP-PUBLIQUE-OU-DNS>:8080`.

### Capture recommandée

> **[CAPTURE 6]** — Terminal SSH affichant `docker ps`, `curl` réussi et accès depuis le navigateur.

![Serveur distant](images/server_def.jpeg)

Chemin source GitHub : `images/server_def.jpeg`.

### Étape 5.4 — Lancer Odoo et pgAdmin sur le serveur

```bash
docker compose -p odoo -f docker-compose.odoo.yml up -d
docker compose -p pgadmin -f docker-compose.pgadmin.yml up -d

docker compose -p odoo -f docker-compose.odoo.yml ps
docker compose -p pgadmin -f docker-compose.pgadmin.yml ps

curl -I http://localhost:8069/
curl -I http://localhost:5050/
```

Pour un accès sécurisé, place Nginx devant les services avec Let's Encrypt. Ne laisse pas l'interface pgAdmin publique avec les mots de passe de démonstration.

### Capture recommandée

> **[CAPTURE 7]** — Résultat des deux commandes `docker compose ps` et des deux adresses DNS/IP accessibles.

![Déploiement Docker distant](images/pipeline.jpeg)

Chemin source GitHub : `images/pipeline.jpeg`.

## 6. Déploiement sur Heroku

Heroku n'exécute pas directement le trio Docker Compose. Déploie l'application Flask séparément, puis héberge Odoo et pgAdmin sur un serveur ou un autre service compatible Docker.

### Étape 6.1 — Préparer Heroku

```powershell
heroku login
heroku container:login
heroku create <NOM-APPLICATION>
```

### Étape 6.2 — Construire et publier depuis la racine du projet

```powershell
docker build -t registry.heroku.com/<NOM-APPLICATION>/web .
docker push registry.heroku.com/<NOM-APPLICATION>/web
heroku container:release web -a <NOM-APPLICATION>
```

### Étape 6.3 — Configurer les liens

```powershell
heroku config:set ODOO_URL="https://odoo.example.com" -a <NOM-APPLICATION>
heroku config:set PGADMIN_URL="https://pgadmin.example.com" -a <NOM-APPLICATION>
heroku open -a <NOM-APPLICATION>
heroku logs --tail -a <NOM-APPLICATION>
```

L'image écoute sur le port `8080`, alors que Heroku utilise généralement sa variable `PORT`. La version actuelle utilise un port fixé dans `app.py`; si tu trouves que le déploiement Heroku échoue, adapte la ligne `app.run` avec `port=int(os.environ.get('PORT', 8080))` avant le déploiement.

## 7. Déploiement local avec Vagrant, Jenkins et Ansible

### Étape 7.1 — Démarrer les trois VM

Depuis la racine du projet sur Windows :

```powershell
vagrant up
vagrant status
```

Adresses définies dans `Vagrantfile` :

| VM | Adresse privée | Rôle |
|---|---|---|
| Jenkins | `192.168.56.10` | Pipeline CI/CD |
| app | `192.168.56.11` | Flask + pgAdmin |
| odoo | `192.168.56.12` | Odoo + PostgreSQL |

### Capture recommandée

> **[CAPTURE 8]** — Résultat de `vagrant status` avec les trois VM actives.

![Statut des VM Vagrant](images/projet-fil-rouge/06-vagrant-status.png)

Chemin source GitHub : `images/projet-fil-rouge/06-vagrant-status.png`.

### Étape 7.2 — Démarrer Jenkins

```powershell
vagrant ssh jenkins
cd /vagrant/jenkins-tools
docker compose up -d
docker ps
```

Ouvre :

```text
http://192.168.56.10:8080
```

Si Ansible manque dans Jenkins :

```bash
docker exec -u root jenkins bash -lc 'apt-get update && apt-get install -y ansible openssh-client'
docker exec jenkins ansible-playbook --version
```

### Capture recommandée

> **[CAPTURE 9]** — Interface Jenkins ouverte et conteneurs Jenkins actifs.

![Interface Jenkins](images/projet-fil-rouge/accueiljenkins.PNG)

Chemin source GitHub : `images/projet-fil-rouge/accueiljenkins.PNG`.

### Étape 7.3 — Configurer les credentials Jenkins

Dans **Manage Jenkins > Credentials > System > Global credentials**, crée :

| ID | Type | Information |
|---|---|---|
| `kady199-dockerhub` | Username with password | Compte Docker Hub |
| `ansible-ssh-key` | SSH Username with private key | Clé utilisée pour les VM app et Odoo |
| `github-token` | Secret text | Nécessaire seulement pour le Tag & Release |

Ne stocke jamais un mot de passe ou un token dans `Jenkinsfile`, `releases.txt` ou une capture.

### Étape 7.4 — Créer le job Pipeline

Dans Jenkins :

1. **New Item** > `ic-webapp-pipeline` > **Pipeline**.
2. Sélectionne **Pipeline script from SCM**.
3. SCM : **Git**.
4. Repository URL : ton dépôt Git.
5. Branch Specifier : `*/main`.
6. Script Path : `Jenkinsfile`.
7. Lance **Build Now**.

### Capture recommandée

> **[CAPTURE 10]** — Configuration du job et début du premier build. Masque les credentials.

![Job Jenkins configuré](images/projet-fil-rouge/07-jenkins-job.png.PNG)

Chemin source GitHub : `images/projet-fil-rouge/07-jenkins-job.png.PNG`.

### Étape 7.5 — Vérifier le résultat Ansible

Sur la VM Odoo :

```bash
docker ps
curl -I http://localhost:8069/
```

Sur la VM app :

```bash
curl -I http://localhost:5050/
curl -I http://localhost:8080/
docker ps
```

Pages accessibles depuis ton navigateur :

```text
http://192.168.56.12:8069
http://192.168.56.11:5050
http://192.168.56.11:8080
```

### Capture recommandée

> **[CAPTURE 11]** — Console du pipeline réussi et conteneurs visibles sur les VM app/Odoo.

![Pipeline Jenkins réussi](images/projet-fil-rouge/stage%20complet.PNG)

Chemin source GitHub : `images/projet-fil-rouge/stage complet.PNG`.

## 8. Déploiement distant avec Jenkins + Ansible

Adapte `ansible/inventory.ini` avec les vraies adresses :

```ini
[app]
app1 ansible_host=<IP-OU-DNS-APP> ansible_user=<UTILISATEUR_SSH>

[odoo]
odoo1 ansible_host=<IP-OU-DNS-ODOO> ansible_user=<UTILISATEUR_SSH>
```

Depuis Jenkins ou une machine avec Ansible :

```bash
ansible-playbook -i ansible/inventory.ini deploy.yml \
  --private-key /chemin/cle-privee \
  -e "web_image=<DOCKERHUB_USER>/ic-webapp:1.1" \
  -e "webapp_odoo_url=<URL-ODOO-PUBLIQUE>" \
  -e "webapp_pgadmin_url=<URL-PGADMIN-PUBLIQUE>" \
  --check

ansible-playbook -i ansible/inventory.ini deploy.yml \
  --private-key /chemin/cle-privee \
  -e "web_image=<DOCKERHUB_USER>/ic-webapp:1.1" \
  -e "webapp_odoo_url=<URL-ODOO-PUBLIQUE>" \
  -e "webapp_pgadmin_url=<URL-PGADMIN-PUBLIQUE>"
```

La première commande est une simulation `--check`. Lance la seconde seulement après absence d'erreur.

## 9. Kubernetes

### 9.1 — Local avec Minikube

```powershell
minikube start --driver=docker
kubectl get nodes
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/
kubectl get pods,svc,pvc -n icgroup
```

Attends les états :

```text
PVC -> Bound
Pods -> Running
```

Récupère les URL exposées :

```powershell
minikube service odoo-service -n icgroup --url
minikube service pgadmin-service -n icgroup --url
```

### Capture recommandée

> **[CAPTURE 12]** — `kubectl get pods,svc,pvc -n icgroup` et URL Minikube ouverte.

![Kubernetes Docker](images/projet-fil-rouge/k8_1%20docker.PNG)

![Ressources Kubernetes créées](images/projet-fil-rouge/k8_created.PNG)

Chemins source GitHub : `images/projet-fil-rouge/k8_1 docker.PNG` et `images/projet-fil-rouge/k8_created.PNG`.

### 9.2 — Cluster cloud AWS EKS ou autre Kubernetes

```bash
kubectl config use-context <NOM-DU-CONTEXTE>
kubectl apply --dry-run=client -f k8s/
kubectl apply -f k8s/
kubectl get pods,svc,pvc -n icgroup
```

Avant la production :

- remplace les `hostPath` éventuels par un StorageClass fourni par le cloud;
- remplace les mots de passe en clair par des Kubernetes Secrets;
- remplace les services `NodePort` par `LoadBalancer` ou Ingress;
- configure TLS avec cert-manager ou le gestionnaire du fournisseur;
- limite l'accès administratif à pgAdmin avec pare-feu, VPN ou authentification.

## 10. Vérifications finales

### Docker local

```powershell
docker ps -a
docker compose -p odoo-local -f docker-compose.odoo.yml ps
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml ps
```

### Kubernetes

```bash
kubectl get all,pvc -n icgroup
kubectl get events -n icgroup --sort-by=.lastTimestamp
kubectl logs -n icgroup deployment/odoo-deployment
```

### Serveur distant

```bash
curl -I http://localhost:8080/
curl -I http://localhost:8069/
curl -I http://localhost:5050/
docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}'
```

## 11. Dépannage

- **`docker compose` demande le réseau `odoo_net`** : démarre d'abord `docker-compose.odoo.yml`.
- **Ansible refuse la connexion SSH** : vérifie le port 22, l'utilisateur, la clé privée, les règles firewall et `ansible/inventory.ini`.
- **Odoo ne démarre pas** : vérifie `odoo_app` et `odoo_db`, puis consulte les logs des deux services.
- **pgAdmin ne voit pas PostgreSQL** : vérifie `pgadmin/servers.json` et la valeur `HOST` vers le service PostgreSQL.
- **Lien incorrect dans la page Flask** : corrige `releases.txt` et reconstruis l'image, puis relance le conteneur.
- **Jenkins ne voit pas Docker** : vérifie le socket Docker monté et les paramètres de `jenkins-tools/`.
- **PVC `Pending` sur Kubernetes** : vérifie le StorageClass et les ressources disponibles du cluster.
- **Secret exposé** : retire immédiatement le secret, change le mot de passe ou le token concerné, puis utilise Jenkins Credentials, Ansible Vault ou Kubernetes Secrets.

## 12. Liste des fichiers importants

```text
app.py                         application Flask
Dockerfile                     construction de ic-webapp
releases.txt                   URLs et version Docker
Dockerfile + entrypoint.sh     démarrage du conteneur web
docker-compose.odoo.yml        Odoo + PostgreSQL
docker-compose.pgadmin.yml     pgAdmin + serveur préconfiguré
ansible/inventory.ini          inventaire des VM ou serveurs
ansible/deploy.yml             playbook principal
Jenkinsfile                    pipeline CI/CD
Vagrantfile                    lab Jenkins/app/Odoo
k8s/                           manifests Kubernetes
pgadmin/servers.json           connexion pgAdmin vers PostgreSQL
```

