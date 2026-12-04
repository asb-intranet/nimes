# ASB V129 — planning
1. Sauvegarder la base et la V128. Dans Supabase SQL Editor, exécuter schema-v129.sql intégralement (transaction). Ne pas déployer si erreur.
2. Importer les fichiers de la mise à jour dans GitHub en respectant les dossiers. Attendre Vercel Ready puis Ctrl+F5.
3. Tester sur des chantiers fictifs : matin 08:00–11:30, après-midi 13:00–16:30, chacun 0,5 jour; journée entière 1 jour; horaires libres au prorata de 7 h sans pause. Vérifier coût 120+120 pour un coût journalier de 240. Les anciennes lignes sans fraction restent à 1 jour.
4. Tester chevauchement refusé, création multi-salariés, prestations et matériel, suppression/modification d'un jour, glisser-déposer, affichage salarié et notifications. Vérifier la période comptable et les exports.
5. Les nouvelles périodes excluent les week-ends par défaut; les modifications de périodes existantes gardent des dates continues. Les prestations sont partagées à la création; une modification de créneau isole ses prestations pour ne pas modifier celles des autres. Les anciennes prestations restent en base. Les créneaux sont affichés par horaires dans les cellules, pas sur deux pistes fixes.
Validation locale : syntaxe TSX uniquement; compilation complète et exécution SQL à valider en environnement de test. Aucune modification des clés ou webhooks.
