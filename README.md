# Projet fil rouge DevOps — IC GROUP

Ce dépôt réunit une application Flask conteneurisée, un pipeline Jenkins/Ansible, les services Odoo et pgAdmin, ainsi que des manifests Kubernetes.

## Sommaire

- [Deux parcours de déploiement](#deux-parcours-de-déploiement)
- [Contrôle de conformité du TP](#contrôle-de-conformité-du-tp)
- [Architecture et ports](#architecture-et-ports)
- [Prérequis](#prérequis)
- [Étape 1 — Configurer, construire et lancer la webapp](#étape-1--configurer-construire-et-lancer-la-webapp)
- [Étape 2 — Lancer Odoo et pgAdmin](#étape-2--lancer-odoo-et-pgadmin)
- [Étape 3 — Déployer avec Jenkins et Ansible](#étape-3--déployer-avec-jenkins-et-ansible)
- [Étape 4 — Déployer sur Kubernetes](#étape-4--déployer-sur-kubernetes)
- [Vérifier et arrêter les services](#vérifier-et-arrêter-les-services)
- [Dépannage](#dépannage)
- [Captures du TP — parcours local](#captures-du-tp--parcours-local)

## Deux parcours de déploiement

Choisis **un seul parcours pour ta démonstration principale**. Les deux utilisent les mêmes fichiers applicatifs, mais leur niveau d’exposition et leurs prérequis diffèrent.

| Critère | Parcours A — Déploiement local | Parcours B — Déploiement en ligne |
|---|---|---|
| **Infrastructure** | Docker Compose sur le poste ou trois VM Vagrant/VirtualBox | VM ou machines cloud accessibles en SSH |
| **Accès** | `localhost` ou réseau privé `192.168.56.x` | Adresse publique ou DNS du serveur |
| **CI/CD** | Jenkins dans la VM locale | Jenkins sur une VM serveur ou un Jenkins hébergé |
| **Sécurité** | Lab uniquement | Secrets, pare-feu, TLS et mots de passe à modifier |
| **Objectif** | Développer, tester et produire les captures du rapport | Déployer et vérifier depuis les hôtes distants |

> **Important :** les liens générés dans l’image Flask viennent de `releases.txt`. Pour le parcours local Vagrant, utilise les adresses privées ci-dessus ; pour le parcours en ligne, utilise les URL réellement joignables depuis le navigateur.

## Contrôle de conformité du TP

Le projet est aligné sur les consignes principales :

- `releases.txt` contient exactement trois lignes à deux colonnes : ODOO_URL, PGADMIN_URL et VERSION.
- Le pipeline lit ces trois valeurs, construit l’image Docker avec la version courante et publie le tag correspondant.
- Les fichiers `docker-compose.odoo.yml` et `docker-compose.pgadmin.yml` sont disponibles pour les deux services.
- Les rôles Ansible `odoo_role` et `pgadmin_role` sont exécutés sur les groupes `odoo` et `app`.
- Les manifests Kubernetes utilisent le namespace `icgroup`, le label `env=prod` et des PVC pour les données.
- Les captures du parcours local sont laissées à compléter dans la section dédiée ci-dessous.

### Audit des versions, tags et releases

- La version actuelle enregistrée dans `releases.txt` est `1.1` ; elle produit donc les tags Docker `kady199/ic-webapp:1.1`.
- Le dépôt ne contient actuellement aucun tag Git local.
- Le stage Jenkins **Tag & Release** est volontairement optionnel : il s’exécute uniquement sur la branche `main` lorsque le paramètre `BUMP_VERSION` est activé.
- Lorsqu’il est exécuté, il incrémente la version courante, met à jour `releases.txt`, crée un tag Git annoté `vX.Y.Z` et pousse le commit ainsi que les tags vers GitHub.
- Ce stage ne crée pas actuellement une release GitHub avec des artefacts ; il crée un tag Git et un commit de mise à jour de version. Cette formulation doit donc être comprise comme « tagging + commit de release », pas comme une release GitHub complète.
- Pour une première démonstration conforme à l’exemple du TP, la version Docker peut être fixée à `1.0` dans `releases.txt`, puis le pipeline pourra créer les versions suivantes après activation de `BUMP_VERSION`.

## Architecture et ports

| Service | Rôle | Local | En ligne avec le Vagrantfile |
|---|---|---|---|
| Jenkins | Pipeline CI/CD | VM Jenkins | `http://192.168.56.10:8080` |
| Webapp Flask | Site vitrine | `http://localhost:8080` | `http://192.168.56.11:8080` après son lancement sur la VM app |
| pgAdmin | Interface PostgreSQL | `http://localhost:5050` | `http://192.168.56.11:5050` |
| Odoo | ERP | `http://localhost:8069` | `http://192.168.56.12:8069` |
| Kubernetes | Services du projet | URL Minikube | URL du cluster, après adaptation des manifests |

Les adresses `192.168.56.x` sont le réseau privé défini dans le `Vagrantfile`. Pour un cloud, remplace-les par les IP ou noms DNS de tes machines.

## Prérequis

### Parcours local

- Git
- Docker avec le plugin Docker Compose v2
- Pour la maquette multi-VM : Vagrant et VirtualBox
- Pour Kubernetes local : kubectl et Minikube

### Parcours en ligne

- Un compte Docker Hub et un dépôt accessible pour l’image `kady199/ic-webapp`
- Une VM Jenkins et des machines Linux accessibles en SSH depuis Jenkins
- Docker Engine et le plugin Compose v2 sur les machines qui exécutent les conteneurs
- Ansible installé dans l’environnement d’exécution Jenkins
- Des identifiants Jenkins configurés (voir l’étape 3)
- Un cluster Kubernetes si tu suis le parcours Kubernetes en ligne

## Étape 1 — Configurer, construire et lancer la webapp

La configuration se trouve dans `releases.txt` :

```text
ODOO_URL https://www.odoo.com
PGADMIN_URL https://www.pgadmin.org
VERSION 1.1
```

Le Dockerfile lit ce fichier pendant la construction de l’image. Avant de construire, indique les URL auxquelles les utilisateurs du site pourront réellement accéder. Pour le Vagrantfile fourni, par exemple :

```text
ODOO_URL http://192.168.56.12:8069
PGADMIN_URL http://192.168.56.11:5050
VERSION 1.1
```

Pour une machine cloud, utilise plutôt ses noms DNS ou IP publiques. Évite `localhost` dans les liens d’une image déployée sur un serveur : dans le navigateur, `localhost` désigne l’ordinateur de la personne qui consulte le site.

### Cas A — Local, avec un conteneur Docker

À la racine du dépôt :

```bash
docker build -t ic-webapp:local .
docker run -d --name ic-webapp-local -p 8080:8080 ic-webapp:local
curl -fsS http://localhost:8080/
```

Ouvre ensuite `http://localhost:8080` dans le navigateur. Pour arrêter le conteneur :

```bash
docker stop ic-webapp-local
docker rm ic-webapp-local
```

### Cas B — En ligne, avec Docker Hub

Construis et publie l’image avec la version définie dans `releases.txt` :

```bash
docker login -u kady199
docker build -t kady199/ic-webapp:1.1 .
docker push kady199/ic-webapp:1.1
```

Le pipeline Jenkins réalise ces opérations automatiquement, puis Ansible lance `ic-webapp` sur la VM `app` avec la version publiée et les URL de `releases.txt`.

Pour vérifier le déploiement sans lancer un autre conteneur manuellement :

```bash
curl -I http://192.168.56.11:8080/
```

L’application sera accessible à `http://<IP-ou-DNS-de-app>:8080`. Remplace `1.1` par la valeur de `VERSION` dans `releases.txt`.

## Étape 2 — Lancer Odoo et pgAdmin

Les fichiers Compose de la racine permettent de démarrer les services localement. Les rôles Ansible fournissent les fichiers Compose pour les serveurs distants.

### Cas A — Local, avec Docker Compose

À la racine du dépôt :

```bash
docker compose -p odoo-local -f docker-compose.odoo.yml up -d
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml up -d
```

Vérifie les services :

```bash
docker compose -p odoo-local -f docker-compose.odoo.yml ps
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml ps
```

Ouvre `http://localhost:8069` pour Odoo et `http://localhost:5050` pour pgAdmin. Les identifiants de démonstration par défaut de pgAdmin sont `admin@local` / `admin`.

Pour arrêter les services sans supprimer leurs volumes :

```bash
docker compose -p odoo-local -f docker-compose.odoo.yml down
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml down
```

### Cas B — En ligne, avec Ansible

Le pipeline applique les rôles suivants :

- `odoo_role` sur le groupe Ansible `odoo`
- `pgadmin_role` sur le groupe Ansible `app`

L’inventaire livré pour le lab Vagrant est `ansible/inventory.ini` :

```ini
[app]
app1 ansible_host=192.168.56.11 ansible_user=vagrant

[odoo]
odoo1 ansible_host=192.168.56.12 ansible_user=vagrant
```

Pour des serveurs cloud, remplace les adresses par les IP/DNS et l’utilisateur SSH de tes machines (par exemple `ubuntu`). Jenkins doit pouvoir joindre ces hôtes sur le port SSH. Les ports web à rendre accessibles sont 8069 pour Odoo et 5050 pour pgAdmin ; limite l’accès aux interfaces d’administration aux réseaux autorisés.

Les rôles utilisent des projets Compose séparés (`odoo` et `pgadmin`) afin que le nettoyage d’un service ne supprime pas l’autre. Les données persistantes sont placées sous `/opt/odoo/data` et `/opt/pgadmin/data` sur les hôtes.

> Les mots de passe par défaut des rôles et des fichiers Compose sont destinés à un lab. Change-les avant un déploiement public et ne commite pas de secrets.

Le rôle `pgadmin_role` rend `/opt/pgadmin/servers.json` puis le monte en lecture seule dans `/pgadmin4/servers.json`. Pour le lab, la connexion pointe vers `192.168.56.12:5432` (PostgreSQL Odoo) ; adapte `pgadmin_db_host` pour un environnement cloud. En local, `pgadmin/servers.json` pointe vers le service Compose `db` sur le réseau partagé `odoo_net`.

## Étape 3 — Déployer avec Jenkins et Ansible

### Cas A — Lab local avec Vagrant/VirtualBox

Depuis la racine du dépôt sur la machine hôte :

```bash
vagrant up
vagrant status
```

Les VM sont définies ainsi :

- `jenkins` : `192.168.56.10`
- `app` : `192.168.56.11`
- `odoo` : `192.168.56.12`

Démarre Jenkins dans la VM Jenkins :

```bash
vagrant ssh jenkins
cd /vagrant/jenkins-tools
docker compose up -d
```

Jenkins utilise le socket Docker de la VM pour construire et lancer les conteneurs. L’image Jenkins fournie n’inclut pas Ansible par défaut ; vérifie sa présence avec :

```bash
docker exec jenkins ansible-playbook --version
```

Si nécessaire, installe Ansible dans le conteneur en tant que root :

```bash
docker exec -u root jenkins bash -lc 'apt-get update && apt-get install -y ansible openssh-client'
```

Cette installation dans un conteneur existant n’est pas conservée après sa recréation. Pour un environnement durable, ajoute Ansible à une image Jenkins personnalisée.

### Cas B — En ligne, avec des VM cloud

Crée trois machines Linux (Jenkins, app/pgAdmin et Odoo), ou adapte le nombre de machines selon tes besoins. Installe Docker et Compose sur les hôtes de déploiement. Sur Jenkins, installe Docker CLI et Ansible et configure une clé SSH autorisée sur les serveurs app et Odoo.

Mets à jour `ansible/inventory.ini` avec les hôtes cloud :

```ini
[app]
app1 ansible_host=<IP-ou-DNS-app> ansible_user=<utilisateur-ssh>

[odoo]
odoo1 ansible_host=<IP-ou-DNS-odoo> ansible_user=<utilisateur-ssh>
```

Configure les règles réseau pour que Jenkins atteigne app et Odoo en SSH. Ouvre les ports 8080, 5050 et 8069 selon les services à exposer ; ne publie pas les interfaces d’administration sans contrôle d’accès.

### Configurer les credentials et le job Jenkins

Dans **Administrer Jenkins → Credentials → System → Global credentials**, crée :

| ID | Type | Utilisation |
|---|---|---|
| `kady199-dockerhub` | Username with password | Connexion et push Docker Hub |
| `ansible-ssh-key` | SSH Username with private key | Connexion aux machines app et Odoo ; utilisateur correspondant à l’inventaire |
| `github-token` | Secret text | Push Git et tag lorsque `BUMP_VERSION` est activé |

Dans Jenkins, crée un job Pipeline avec **Pipeline script from SCM** :

- SCM : Git
- URL : `https://github.com/kadybah199-devops/projet-fils-rouge.git`
- Branche : `*/main`
- Script Path : `Jenkinsfile`
- Décoche **Lightweight checkout** si le chargement du Jenkinsfile échoue avec une erreur GitSCMFileSystem.

Le pipeline exécute le checkout, lit la version, construit l’image, lance le smoke test, pousse l’image sur Docker Hub uniquement après succès, puis exécute `ansible/deploy.yml`. `Tag & Release` s’exécute uniquement sur `main` avec le paramètre `BUMP_VERSION` activé. Un webhook GitHub est nécessaire pour déclencher le job à chaque push ; sinon, utilise **Build Now**.

Pour lancer le job de seed depuis la VM ou une machine qui joint Jenkins, le script accepte l’URL, le nom d’utilisateur et un token API. Évite de mettre le token directement dans la ligne de commande (historique du shell) ; la création manuelle du job ci-dessus est une alternative.

### Vérifier le déploiement en ligne

Sur la VM Odoo :

```bash
docker ps
curl -I http://localhost:8069/
```

Sur la VM app :

```bash
docker ps
curl -I http://localhost:5050/
curl -I http://localhost:8080/
```

## Étape 4 — Déployer sur Kubernetes

### Cas A — Local, avec Minikube

Démarre Minikube puis vérifie le cluster :

```bash
minikube start --driver=docker
minikube status
```

Applique les manifests du dépôt (namespace, stockage, PostgreSQL, Odoo et pgAdmin) dans l’ordre indiqué par les fichiers :

```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/
kubectl get pods,svc,pvc -n icgroup
```

Attends que les PVC soient `Bound` et que les pods soient `Running`. Récupère les URL locales :

```bash
minikube service odoo-service -n icgroup --url
minikube service pgadmin-service -n icgroup --url
```

### Cas B — En ligne, avec un cluster Kubernetes

Les manifests fournis sont conçus pour le lab Minikube. Avant de les appliquer à un cluster cloud, adapte les volumes persistants au StorageClass du fournisseur, remplace les valeurs de démonstration par des Secrets Kubernetes, et expose les services via un LoadBalancer ou Ingress avec TLS. Une fois le contexte kubectl configuré sur le cluster cible, valide les manifests et applique-les depuis `k8s/`.

Les manifests ne configurent pas à eux seuls un cluster cloud, son stockage ni son DNS.

## Vérifier et arrêter les services

### Docker Compose

```bash
docker compose -p odoo-local -f docker-compose.odoo.yml ps
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml ps
docker compose -p odoo-local -f docker-compose.odoo.yml logs --tail=100
docker compose -p pgadmin-local -f docker-compose.pgadmin.yml logs --tail=100
```

Pour arrêter sans effacer les données, utilise `docker compose ... down` **sans** `-v`. N’utilise pas `docker volume prune` si tu veux conserver les données.

### Kubernetes

```bash
kubectl get all,pvc -n icgroup
kubectl get events -n icgroup --sort-by=.lastTimestamp
kubectl logs -n icgroup deployment/odoo-deployment
```

## Dépannage

- **Le pipeline réussit mais Odoo n’apparaît pas :** vérifie `docker ps -a` et `docker compose -p odoo -f /tmp/odoo-docker-compose.yml ps -a` sur l’hôte Odoo. Consulte les logs du conteneur et vérifie `http://<IP-ODOO>:8069`.
- **Conflit de nom de conteneur :** un ancien conteneur peut encore utiliser `odoo_container` ou `pgadmin_container`. Inspecte-le avant de le supprimer ; ne supprime pas ses volumes sans sauvegarde.
- **Ansible ne joint pas les VM :** contrôle l’inventaire, l’utilisateur SSH, la clé Jenkins, le réseau et le port 22.
- **Le smoke test Jenkins échoue :** le conteneur temporaire doit partager un réseau Docker avec Jenkins ; le Jenkinsfile utilise `jenkins-tools_default`.
- **Docker fonctionne sur l’hôte mais pas dans Jenkins :** vérifie le montage du socket `/var/run/docker.sock` et la présence du binaire Docker dans le conteneur Jenkins.
- **Le job ne se déclenche pas après un push :** vérifie le webhook GitHub ; sans webhook, lance le job avec **Build Now**.

## Arborescence utile

- `Dockerfile`, `app.py`, `templates/` : webapp Flask
- `releases.txt` : URL affichées par la webapp et numéro de version
- `docker-compose.odoo.yml`, `docker-compose.pgadmin.yml` : parcours Compose local
- `Jenkinsfile`, `jenkins-tools/`, `jenkins/` : serveur et job Jenkins
- `ansible/inventory.ini`, `ansible/deploy.yml`, `ansible/roles/` : déploiement distant
- `Vagrantfile`, `scripts/install_docker.sh` : lab multi-VM local
- `k8s/` : manifests Kubernetes du lab Minikube

## Captures du TP — parcours local

Utilise cette liste comme plan de compte rendu. Crée le dossier `docs/captures/`, prends une capture à chaque étape, puis remplace chaque emplacement ci-dessous par l’image correspondante. Exemple :

```markdown
![Image Docker construite localement](docs/captures/02-image-docker.png)
```

Ne montre pas de mot de passe, token, clé privée SSH ou autre secret dans les captures.

### Étape 1 — Webapp Flask

#### 1.1 Configuration du projet
> **📷 Capture à insérer ici :** `docs/captures/01-configuration-releases.png`  
> **Description :** Montrer `releases.txt` avec les URL locales d’Odoo et de pgAdmin et la version de l’image.

#### 1.2 Construction de l’image
> **📷 Capture à insérer ici :** `docs/captures/02-build-image.png`  
> **Description :** Montrer la commande `docker build` terminée sans erreur et l’image `ic-webapp:local` visible dans `docker images`.

#### 1.3 Lancement et test local
> **📷 Capture à insérer ici :** `docs/captures/03-webapp-locale.png`  
> **Description :** Montrer le conteneur Flask en cours d’exécution et la page d’accueil ouverte sur `http://localhost:8080`.

### Étape 2 — Odoo et pgAdmin

#### 2.1 Odoo et PostgreSQL avec Compose
> **📷 Capture à insérer ici :** `docs/captures/04-odoo-compose.png`  
> **Description :** Montrer les services Odoo et PostgreSQL actifs avec `docker compose ps`, puis l’interface Odoo accessible sur `http://localhost:8069`.

#### 2.2 pgAdmin avec Compose
> **📷 Capture à insérer ici :** `docs/captures/05-pgadmin-compose.png`  
> **Description :** Montrer le conteneur pgAdmin actif et la page de connexion ouverte sur `http://localhost:5050`. Masquer le mot de passe s’il apparaît.

### Étape 3 — Lab local Vagrant, Jenkins et Ansible

#### 3.1 Machines virtuelles du lab
> **📷 Capture à insérer ici :** `docs/captures/06-vagrant-status.png`  
> **Description :** Montrer `vagrant status` avec les VM Jenkins, app et Odoo démarrées.

#### 3.2 Jenkins et configuration du job
> **📷 Capture à insérer ici :** `docs/captures/07-jenkins-job.png`  
> **Description :** Montrer le job `ic-webapp-pipeline` configuré pour lire `Jenkinsfile` depuis la branche `main`. Ne pas afficher les credentials.

#### 3.3 Checkout et lecture des métadonnées
> **📷 Capture à insérer ici :** `docs/captures/08-checkout-metadata.png`  
> **Description :** Montrer les étapes Checkout et Read metadata réussies, avec la version et les URL lues depuis `releases.txt`.

#### 3.4 Build, push et smoke test
> **📷 Capture à insérer ici :** `docs/captures/09-build-push-smoke.png`  
> **Description :** Montrer Build Docker image, Smoke Test puis Push Docker image en succès. Masquer toute valeur de credential.

#### 3.5 Déploiement Ansible
> **📷 Capture à insérer ici :** `docs/captures/10-ansible-deploy.png`  
> **Description :** Montrer le déploiement terminé sans échec pour les hôtes prévus : Odoo sur le groupe `odoo` et pgAdmin sur le groupe `app`.

#### 3.6 Vérification d’Odoo sur la VM
> **📷 Capture à insérer ici :** `docs/captures/11-odoo-vm.png`  
> **Description :** Montrer `docker ps` avec `odoo_container` et `odoo_db`, puis Odoo accessible sur `http://192.168.56.12:8069`.

#### 3.7 Vérification de pgAdmin sur la VM
> **📷 Capture à insérer ici :** `docs/captures/12-pgadmin-vm.png`  
> **Description :** Montrer `pgadmin_container` actif sur la VM app et l’interface accessible sur `http://192.168.56.11:5050`.

#### 3.8 Vérification de la webapp sur la VM
> **📷 Capture à insérer ici :** `docs/captures/13-webapp-vm.png`  
> **Description :** Montrer le conteneur `ic-webapp` créé automatiquement par Ansible sur la VM app et le site sur `http://192.168.56.11:8080`.

