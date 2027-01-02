# MikroTik Home — Manuel d'installation et d'exploitation

## 1. Présentation

Ce dépôt propose des scripts génériques pour RouterOS 6.x : répartition de connexions sur trois liens WAN, basculement automatique (failover), inventaire DHCP, suivi individuel du trafic et alertes. Il ne s'agit ni d'une configuration complète ni de l'export d'un réseau réel. Les scripts sont indépendants et communs à toutes les langues. RouterOS 7 nécessite une adaptation des tables et des marques de routage.

| Fichier | Fonction |
|---|---|
| [balanceo-tres-wan.rsc](../../balanceo-tres-wan.rsc) | Répartit les nouvelles connexions selon les paires d'adresses ; une route préférée et deux routes de secours par table marquée. |
| [monitoreo-failover.rsc](../../monitoreo-failover.rsc) | Surveille chaque WAN grâce à une sonde ICMP externe, Netwatch et des routes de sécurité. |
| [inventario-clientes.rsc](../../inventario-clientes.rsc) | Croise les baux DHCP actifs et la table des hôtes du bridge : IP, nom d'hôte, MAC et port. Lecture seule. |
| [historial-dhcp.rsc](../../historial-dhcp.rsc) | Journal DHCP circulaire de 1 500 événements en mémoire vive. |
| [monitoreo-consumo.rsc](../../monitoreo-consumo.rsc) | Crée des files d'attente par client et surveille le débit. Installation neuve LAB. |
| [actualizacion-clientes.rsc](../../actualizacion-clientes.rsc) | Migration d'un moniteur HOME déjà installé. |
| [actualizacion-clientes-lab.rsc](../../actualizacion-clientes-lab.rsc) | Migration d'un moniteur LAB déjà installé. |
| [TELEGRAM.md](../../TELEGRAM.md) | Guide Telegram en espagnol ; la section 7 ci-dessous en donne la version française. |

### Architecture et paramètres

Trois fournisseurs d'accès sont raccordés au routeur. Le LAN dessert les clients par des commutateurs et des points d'accès. La classification par connexion distribue les sessions ; elle n'additionne pas les débits des liens pour une seule connexion. Les points d'accès peuvent être des bridges ou des relais DHCP convenablement configurés, avec un serveur DHCP central.

| Paramètre | Valeur de référence |
|---|---|
| Répartition des connexions | Trois groupes égaux ; adapter aux capacités effectives |
| Sondes WAN | Toutes les 20 s, délai de réponse maximal de 3 s |
| Historique DHCP | 1 500 événements en RAM, non persistants après redémarrage |
| Mesure du trafic | Toutes les 60 s |
| Seuil d'alerte | Plus de 100 Mbit/s, émission + réception, pendant cinq intervalles consécutifs |
| Équivalent par intervalle de 60 s | 750 000 000 octets |
| Notification | Journal local ; Telegram facultatif |
| Plafond des nouvelles files | 1 Gbit/s par sens, à adapter à la capacité du matériel |

### Prérequis et précautions

- Prévoir un accès administratif local et une solution de récupération indépendante.
- Vérifier la version, les interfaces, les sous-réseaux, les passerelles, CPU et capacité du routeur.
- Le LAN, les WAN, le DHCP, le DNS, le NAT, le pare-feu et la table de routage principale doivent déjà fonctionner. Les scripts ne les créent pas.
- Sauvegarder et exporter la configuration de façon privée. Ne jamais publier de sauvegardes, d'adresses réelles, d'identifiants de clients ni de secrets.
- Utiliser le mode sécurisé (Safe Mode) de WinBox durant les changements réseau. Vérifier l'accès avant d'en sortir.
- FastTrack peut contourner les files simples et les règles de marquage. Vérifier ses interactions et les exceptions nécessaires. Ne pas désactiver arbitrairement des règles de production.
- Ne pas importer les exemples sans les adapter ; ne pas installer simultanément HOME et LAB sur les mêmes clients.

## 2. Équilibrage des trois WAN

1. Télécharger `balanceo-tres-wan.rsc`.
2. Remplacer localement l'interface LAN, le sous-réseau et les trois passerelles/interfaces fictives. Les adresses d'exemple sont réservées à la documentation.
3. Adapter les groupes de répartition aux capacités effectives. Vérifier l'absence de marques et de routes LAB en conflit.
4. Exclure les réseaux internes, l'administration et les services locaux de la classification, en ajoutant les exceptions mangle avant les règles d'équilibrage.
5. Mettre `configured` à `true` seulement après validation des paramètres.
6. Charger le fichier dans Files puis l'importer :

```routeros
/import file-name=balanceo-tres-wan.rsc
/ip route print detail where comment~"LAB-DEFAULT-"
/ip firewall mangle print detail where comment~"LAB-BALANCE-"
```

Les routes marquées et les règles sont créées désactivées. Activer d'abord les routes après vérification de leur accessibilité, puis les règles mangle. La table principale n'est pas créée par l'exemple : la contrôler séparément. Tester la navigation depuis le LAN et les compteurs de mangle avant de quitter Safe Mode.

## 3. Surveillance WAN et basculement automatique

1. Adapter `monitoreo-failover.rsc` aux mêmes passerelles que l'équilibrage.
2. Choisir trois destinations ICMP externes distinctes, joignables et stables. Les destinations du fichier sont fictives.
3. Mettre `configured` à `true` uniquement après adaptation et vérification ; importer en Safe Mode.

```routeros
/import file-name=monitoreo-failover.rsc
/ip route print detail where comment~"LAB-PROBE-"
/tool netwatch print
```

Les routes /32 lient chaque sonde à son WAN. Les routes blackhole empêchent une sonde de répondre par un autre fournisseur si sa route disparaît. Le suffixe des commentaires désigne le WAN physique ; pour surveiller également les routes principales, prévoir les commentaires LAB-DEFAULT-MAIN-A/B/C appropriés.

Après avoir vérifié les routes et les sondes, activer Netwatch :

```routeros
/tool netwatch enable [find where comment~"LAB-WATCH-"]
/tool netwatch print
```

En maintenance contrôlée, désactiver provisoirement uniquement la route fixe d'une sonde (pas la route blackhole). Attendre sa détection, contrôler la route de secours, rétablir immédiatement la route de sonde et vérifier le retour UP. Une panne de la destination ICMP peut provoquer un faux positif ; le basculement ne garantit pas la continuité des sessions NAT déjà ouvertes.

## 4. Inventaire et historique DHCP

Importer `inventario-clientes.rsc` ou exécuter son contenu dans le terminal. Le résultat rapproche les baux DHCP en état bound et les hôtes du bridge. Associer les ports aux points d'accès en fonction du câblage réel. Un client peut utiliser une MAC privée ou ne pas annoncer de nom d'hôte.

- **IP > DHCP Server > Leases** : IP, nom d'hôte, MAC et état du bail.
- **Bridge > Hosts** : MAC apprises et ports.
- **Log** : événements d'attribution et de libération.

Pour un historique circulaire en RAM, importer `historial-dhcp.rsc` puis consulter :

```routeros
/log print where topics~"dhcp"
```

Un bail bound ne prouve pas une présence actuelle. L'inventaire n'inspecte pas le contenu des communications. DHCP seul ne mesure pas le volume de trafic.

## 5. Installation neuve du suivi du trafic (LAB)

Vérifier qu'aucune autre file simple ne couvre les mêmes adresses et que le chemin du trafic n'est pas contourné par FastTrack. Importer en Safe Mode :

```routeros
/import file-name=monitoreo-consumo.rsc
/system script run LAB-TRAFFIC-SYNC
/queue simple print stats where comment~"^LAB-TRAFFIC-"
```

Le moniteur crée une file par bail IPv4 DHCP bound. Son nom est `nom-d-hôte - MAC`. Le nom d'hôte est limité à 48 caractères ASCII autorisés ; les autres deviennent des traits de soulignement. Si le nom est vide, la valeur DESCONOCIDO est utilisée. Le commentaire `LAB-TRAFFIC-<MAC>` (ou HOME pour l'installation correspondante) est la clé stable.

Les files existantes sont réutilisées, leur nom et leur cible actualisés si nécessaire, et leur limite conservée. Les nouvelles files ont un plafond de 1 Gbit/s par sens. Les files sans bail bound sont désactivées. Ce mécanisme n'authentifie pas les clients et ne détecte pas en temps réel la déconnexion Wi-Fi.

Générer du trafic normal, vérifier les compteurs, la navigation, les limites, la charge CPU et la latence. Initialiser une première mesure puis activer le planificateur, qui est désactivé à l'installation :

```routeros
/system script run LAB-TRAFFIC-ALERT
/system scheduler enable [find where name="LAB-TRAFFIC-MONITOR"]
```

Dans **Queues > Simple Queues**, consulter Target, Rate, Bytes et Packets. Le débit est mesuré en additionnant les octets émis et reçus entre deux échantillons. Plus de 750 000 000 octets en 60 secondes équivaut à plus de 100 Mbit/s. Cinq intervalles consécutifs au-dessus du seuil déclenchent une alerte dans Log ; la notification n'est envoyée qu'une fois par épisode. Cette valeur est un seuil d'alerte, pas une limitation à 100 Mbit/s ni un quota de données.

Si le débit redescend au seuil ou en dessous, si l'adresse cible change, si la file est désactivée, si la mesure devient invalide ou si le compteur recule, le comptage est réinitialisé. La première mesure établit uniquement la référence. Ne pas lancer le script ALERT manuellement pendant le fonctionnement du planificateur, car cela fausserait les intervalles.

## 6. Migration d'un moniteur existant (HOME ou LAB)

Ne pas réimporter l'installateur LAB sur un moniteur en service. La migration remplace les sources des deux scripts existants ; elle ne crée pas de planificateur et ne modifie ni routage, ni NAT, ni pare-feu. Choisir le fichier correspondant au préfixe existant.

Exemple HOME :

1. Se connecter localement à WinBox, confirmer RouterOS 6.x, sauvegarder les sources précédentes et la configuration en privé.
2. Identifier le planificateur réel. Vérifier qu'il exécute SYNC puis ALERT toutes les minutes.

```routeros
/system scheduler print detail where name="HOME-TRAFFIC-MONITOR"
/system script print detail where name~"^HOME-TRAFFIC-"
/queue simple print stats where comment~"^HOME-TRAFFIC-"
```

3. Suspendre le planificateur et attendre la fin des tâches.

```routeros
/system scheduler disable [find where name="HOME-TRAFFIC-MONITOR"]
/system script job print
```

4. Charger et importer le fichier de migration en Safe Mode :

```routeros
/import file-name=actualizacion-clientes.rsc
/system script run HOME-TRAFFIC-SYNC
/queue simple print stats where comment~"^HOME-TRAFFIC-"
```

5. Vérifier les noms, les MAC, les cibles, les limites, la navigation et l'évolution des compteurs. Initialiser la mesure puis reprendre l'exécution périodique :

```routeros
/system script run HOME-TRAFFIC-ALERT
/system scheduler enable [find where name="HOME-TRAFFIC-MONITOR"]
```

6. Contrôler Run Count, les erreurs de script et Log ; quitter Safe Mode seulement après validation.

Pour une installation LAB existante, remplacer HOME par LAB dans les commandes et utiliser `actualizacion-clientes-lab.rsc`. Si le planificateur réel porte un autre nom, l'arrêter explicitement avant la migration. En cas d'erreur, laisser ce planificateur arrêté, restaurer les sources précédentes, vérifier les files et réactiver uniquement le planificateur approprié. Les changements de cible ou la version du système peuvent réinitialiser les statistiques ; leur conservation n'est pas garantie.

## 7. Notifications Telegram (facultatif)

Le nouveau module envoie trois types de messages : chute WAN (contrôle toutes les 30 secondes, DOWN uniquement), débit cumulé supérieur à 100 Mbps durant cinq mesures consécutives d'une minute, et bilan de consommation par client toutes les quatre heures. Il utilise Netwatch et les files simples existantes sans modifier les routes, le basculement, le NAT ni les files.

### Préparer le bot privé et HTTPS

Créer un bot avec [@BotFather](https://t.me/BotFather), choisir un identifiant se terminant par bot, conserver le jeton dans un gestionnaire de mots de passe et envoyer /start au bot depuis le chat privé destinataire. Utiliser l'exemple PowerShell getUpdates de [TELEGRAM.md](../../TELEGRAM.md) pour obtenir l'identifiant du chat, sans publier le jeton. Vérifier DNS, horloge et certificats TLS de confiance :

~~~routeros
/tool fetch url="https://api.telegram.org/robots.txt" check-certificate=yes keep-result=no
~~~

Si la vérification échoue, obtenir la CA racine publique appropriée auprès de son émetteur officiel, vérifier son empreinte et l'importer. Ne jamais désactiver la vérification des certificats.

Créer un fichier privé ASCII sur une seule ligne JETON_REEL|ID_CHAT_REEL, sans BOM ni saut final. Le nommer LAB-TELEGRAM-PRIVATE.txt ou HOME-TELEGRAM-PRIVATE.txt selon le préfixe du moniteur et le transférer via Files dans WinBox. Supprimer la copie temporaire en clair sur le PC. Le fichier est lisible par les administrateurs du routeur ; utiliser un emplacement persistant si nécessaire et adapter la référence du script. Ne pas publier le fichier, les exports réels ou les sauvegardes privées. Révoquer un jeton exposé via BotFather.

### Installer, tester et activer

Choisir [notificaciones-telegram-lab.rsc](../../notificaciones-telegram-lab.rsc) pour LAB ou [notificaciones-telegram-home.rsc](../../notificaciones-telegram-home.rsc) pour HOME. Le moniteur de trafic et les sondes Netwatch actives du même préfixe doivent exister. Ne pas importer sur un expéditeur déjà présent. Les nouvelles tâches sont désactivées par défaut.

~~~routeros
/import file-name=notificaciones-telegram-lab.rsc
/system scheduler disable [find where name="LAB-TRAFFIC-MONITOR"]
/system script set [find where name="LAB-TRAFFIC-ALERT"] policy=read,write,policy,test
/system scheduler set [find where name="LAB-TRAFFIC-MONITOR"] policy=read,write,policy,test
~~~

Attendre la fin des exécutions du moniteur existant avant de modifier les autorisations. Les politiques policy et test permettent de conserver les variables globales entre les exécutions planifiées ; ne pas contourner le contrôle des permissions.

~~~routeros
:global LABAlertText "TEST TRAFIC"; /system script run LAB-TELEGRAM
:global LABWanTest true; /system script run LAB-WAN-ALERT
/system script run LAB-USAGE-REPORT
:global LABUsageTest true; /system script run LAB-USAGE-REPORT
~~~

Vérifier les trois messages dans le chat autorisé. Les tests n'interrompent pas le WAN et ne réinitialisent pas le bilan. Générer du trafic, reprendre une mesure, vérifier les totaux puis activer :

~~~routeros
/system scheduler enable [find where name="LAB-TRAFFIC-MONITOR"]
/system scheduler enable [find where name="LAB-WAN-MONITOR"]
/system scheduler enable [find where name="LAB-USAGE-MONITOR"]
/system scheduler print detail
/log print where message~"LAB-WAN-ALERT|LAB-USAGE-REPORT|LAB-TELEGRAM"
~~~

Pour HOME, remplacer LAB par HOME dans toutes les commandes. Vérifier Run Count, les compteurs et les journaux. Un test planifié ponctuel avec les mêmes permissions permet de confirmer l'envoi automatique. Un test de coupure physique doit être réalisé en maintenance contrôlée.

### Fonctionnement et limites

Les alertes WAN concernent uniquement DOWN, sans message de rétablissement. Si tous les liens tombent, les messages en attente sont envoyés lorsqu'une sonde revient UP. Une sonde ICMP peut donner un faux positif. Les octets sont mesurés chaque minute par commentaire stable de file ; le bilan comporte nom/MAC, volume montant + descendant en MB décimaux et total général. Le premier bilan arrive quatre heures après initialisation, sans horaire fixe. Après envoi réussi, seuls les accumulateurs de période sont remis à zéro. En cas d'échec, le volume est conservé et l'envoi réessayé ; une livraison partielle de plusieurs pages peut produire des doublons. Réinitialisations des compteurs ou suppression de files entre mesures peuvent perdre des octets ; une MAC aléatoire peut séparer un appareil en plusieurs entrées. Le trafic hors des files n'est pas mesuré. Les données de période et alertes en attente sont en RAM, perdues au redémarrage. Telegram reçoit des métadonnées privées, jamais le contenu de navigation ; utiliser uniquement un chat autorisé.

Pour retirer le module, désactiver et supprimer uniquement les tâches WAN/USAGE-MONITOR, les scripts WAN-ALERT, USAGE-REPORT et TELEGRAM du préfixe choisi, puis le fichier privé s'il n'est plus utilisé. Conserver routes, Netwatch, files et moniteur de trafic local. Voir le [guide espagnol complet](../../TELEGRAM.md).

La méthode a été vérifiée sur RouterOS 6.49.24 : validation TLS, envois manuel et planifié, accumulation réelle d'octets. Les variantes génériques LAB/HOME nécessitent leur propre validation. Aucune coupure physique ni période complète de quatre heures n'a été testée.

## 8. Exploitation et diagnostic

| Symptôme | Points à vérifier |
|---|---|
| Pas d'Internet | Table principale, passerelles, NAT et mangle |
| Basculement incorrect | Sondes, routes /32, blackhole, commentaires, Netwatch |
| Client sans nom | Nom d'hôte DHCP et correspondance MAC |
| Compteurs nuls | FastTrack, chevauchement de files, chemin du trafic |
| Alertes absentes | Intervalle d'une minute, Run Count, droits, logs et seuil |
| Telegram absent | DNS, horloge, TLS, jeton local et chat autorisé |

WinBox : **Queues > Simple Queues** (débit, octets et paquets), **IP > DHCP Server > Leases**, **Bridge > Hosts**, **Tools > Netwatch**, **System > Scripts**, **System > Scheduler** et **Log**.

Valider la navigation et l'administration locale, la récupération des WAN en maintenance contrôlée, les noms et compteurs cohérents, l'alerte sur cinq intervalles, ainsi que la charge CPU et la latence. Les tests de la nouvelle version sont statiques ; une validation réelle sur RouterOS reste nécessaire avant production.

## 9. Retour arrière et limites

- Pour arrêter le moniteur, désactiver le planificateur correspondant puis, si nécessaire, les seules files gérées par son préfixe.
- Pour désactiver l'exemple de surveillance WAN, utiliser `/tool netwatch disable [find where comment~"LAB-WATCH-"]`.
- Pour désactiver l'exemple d'équilibrage, utiliser `/ip firewall mangle disable [find where comment~"LAB-BALANCE-"]`. Vérifier ensuite le fonctionnement de la table principale avant de désactiver les routes marquées.
- Retirer uniquement les composants identifiés par les commentaires de l'exemple, et la règle de journalisation pointant vers CLIENTEVENTS avant son action, si nécessaire. Ne pas supprimer des règles existantes d'un autre service.
- En cas de doute, restaurer une sauvegarde valide depuis une session locale.

Les MAC privées peuvent changer et produire une nouvelle identité. Le moniteur suppose un bail IPv4 DHCP bound par MAC. Les IP statiques, IPv6, le trafic local commuté ou certains chemins FastTrack peuvent ne pas être mesurés. Les compteurs ne constituent pas un historique quotidien ou mensuel persistant ; prévoir un collecteur externe protégé si nécessaire. Respecter la confidentialité et ne pas publier les identifiants réels, les exports, les jetons ou les données de tiers.

## Références

- [Documentation RouterOS](https://manual.mikrotik.com/)
- [Présentation des bots Telegram](https://core.telegram.org/bots/features)
- [Telegram Bot API](https://core.telegram.org/bots/api)
- [Documentation espagnole](../es/GUIA-TECNICA.md)
- [Historique des modifications](../../CHANGELOG-clientes.md)
