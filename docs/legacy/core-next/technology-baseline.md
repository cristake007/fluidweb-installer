# Stack tehnologic

**Stare:** direcție selectată pe baza PoC-urilor; versiunile și contractele de producție rămân de stabilit.

| Strat | Tehnologie |
|---|---|
| Backend | Java + Spring Boot |
| Frontend | Angular |
| UI | NG-ZORRO |
| Stiluri | SCSS |
| Extensii Java | PF4J |
| Bază de date | PostgreSQL |
| ORM pentru entități statice | Hibernate / JPA |
| Securitate | Spring Security |
| Build backend | Maven |

## Dovezi

Repository de experimente: [springbot-test](https://github.com/cristake007/springbot-test).

Rapoartele de rulare furnizate de product owner au confirmat instalare, dezactivare, actualizare și dezinstalare fără restart, entități și tabele proprii, relații și servicii între extensii, precum și autorizare own/team/all, câmpuri, roluri și propagarea accesului între module.

Starea persistentă a experimentului final confirmă contribuțiile de metadata, entitățile și câmpurile configurabile, valorile reținute, recuperarea versiunii anterioare, upgrade v3 și restaurarea după restart. Logul complet Playwright nu a fost furnizat; istoricul arată că s-au parcurs etapele ulterioare, dar nu constituie singur dovada fiecărei aserțiuni din browser.

## Ce nu rezultă din PoC

Nu sunt decise: modelul fizic al entităților dinamice, formatul metadata, runtime-ul frontend comun versus Angular Elements, semnarea extensiilor, atomicitatea tuturor migrărilor, actualizarea concurentă, securitatea extensiilor neîncrezătoare, autentificarea de producție și versiunile exacte. JPA pentru entități statice nu implică faptul că toate entitățile dinamice trebuie mapate ca clase JPA.
