# Configuration Supabase

Les pages publiques utilisent l’API REST de Supabase. Les projets et formations sont publics lorsqu’ils sont publiés/actifs; les messages et demandes d’inscription ne sont lisibles que par un administrateur autorisé. Les images des projets sont stockées dans le bucket public `project-images`.

## Mise en service

1. Créez un projet Supabase et gardez ses identifiants dans un endroit sûr.
2. Dans **SQL Editor**, exécutez le contenu de `supabase-setup.sql`.
3. Dans **Authentication > Users**, créez votre compte administrateur avec un mot de passe solide et activez la confirmation d’adresse e-mail.
4. Dans le SQL Editor, exécutez la requête de rattachement indiquée à la fin de `supabase-setup.sql`, en remplaçant l’adresse fictive par celle du compte créé. Vérifiez qu’une ligne est ajoutée à `public.administrators`.
5. Dans **Project Settings > API**, copiez l’URL du projet et la clé publique `anon`/`publishable` dans `supabase-config.js`.
6. Ne mettez jamais une clé `service_role` ou une clé secrète dans ce dépôt, dans une page HTML ou dans le navigateur.
7. Depuis un serveur local ou GitHub Pages, connectez-vous à `login.html`, créez vos formations dans l’administration, puis ajoutez vos projets.

Les règles RLS du script doivent rester activées. Elles limitent les lectures publiques aux projets publiés et aux formations actives, interdisent au public de lire les messages et inscriptions, et réservent les opérations d’administration aux comptes explicitement enregistrés dans `administrators`.

## Migration des données existantes

Le site ne peut pas transférer automatiquement les anciens documents Firebase vers Supabase sans accès aux deux projets. Après configuration, recréez les formations et projets dans l’administration; récupérez les anciens messages/inscriptions depuis Firebase uniquement si vous avez besoin de les conserver, puis importez-les dans les tables correspondantes en respectant le schéma.

## Vérifications conseillées

- Sans session, le visiteur peut lire uniquement les projets publiés et formations actives, et peut soumettre un formulaire; il ne peut pas lire ni supprimer les soumissions.
- Un compte Supabase Auth absent de `administrators` ne peut pas accéder aux opérations d’administration.
- L’administrateur peut créer, modifier et supprimer des projets et formations, consulter/supprimer les messages et inscriptions.
- Essayez chaque formulaire avec des données valides et invalides. Gardez une politique anti-abus côté serveur si le volume public augmente; les validations HTML et le champ piège ne remplacent pas une limitation de débit/CAPTCHA.
