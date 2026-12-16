# Decizie tehnologică — Java, dovezi și limite

**ACCEPTED — 2026-12-16.** Product owner aprobă Java pentru backendul FluidWeb după testarea mecanismelor arhitecturale. Revizia înlocuiește PHP/Symfony/DBAL; toate deciziile funcționale aprobate rămân normative. Nu se migrează aplicația veche și nu se importă codul PoC.

## Dovezi fixate

- [Cod PoC — commit 89dcee1f404c61a92b815b394e55c6e0c1985952](https://github.com/cristake007/springbot-test/tree/89dcee1f404c61a92b815b394e55c6e0c1985952/java-runtime-poc)
- [Matricea J01–J09](https://github.com/cristake007/springbot-test/blob/89dcee1f404c61a92b815b394e55c6e0c1985952/java-runtime-poc/FEASIBILITY-GATES.md)
- [GitHub Actions 49808375073](https://github.com/cristake007/springbot-test/actions/runs/49808375073): job integration și frontend-federation success.
- Product owner a raportat 29/29 backend PASS și pe serverul Development. CI: 29/29 backend, 5/5 frontend.

| Grupuri | Mecanism probat | Limită |
|---|---|---|
| 01–16 | OSGi hot lifecycle, dependențe, tranzacții, schema fizică, contribuții necunoscute core-ului, sesiune/UUID/PID/WAR/config neschimbate | Fixture-uri restrânse; nu throughput sau contract complet |
| 17–18 | JSON Schema, trei straturi, JSONB, extensibilitate User/Team | Compunere restrânsă; nu Metadata Manager complet |
| 19–21 | jOOQ fără clase generate, filtre tipizate, relații, paging/count, acces, optimistic write și bulk rollback | Predicate și politici fixture; nu compiler generic complet sau algebra finală RBAC/ABAC/ReBAC/SoD |
| 22–24 | Recuperare SQL înainte/după commit, pachete JSON/JAR necunoscute, upgrade aditiv și rollback, zece cicluri de retragere servicii și configurări păstrate | Nu migrări arbitrare, GC classloader garantat sau solver complet |
| 25–29 | Sesiuni native JDBC, CSRF, revocare, expirare, registru/artifact/schema recuperate, uninstall distinct de purge | Identitate sintetică, HTTP loopback; crash în JVM separată cu același registru, restart Liberty controlat pentru restaurare; nu autentificare Production sau multi-node |
| F01–F05 | Angular remote independent, manifest servit prin Java, permisiuni UI fără refresh, shell identic | Java HTTP fixture separat; nu registru OSGi integrat, NG-ZORRO theme sau SDK final |

## Decizia și limitele ei

Java + Open Liberty + Felix + jOOQ sunt baseline-ul backend. Probele demonstrează că nu este necesar un ORM bazat pe clase generate și că lifecycle-ul normal al extensiilor nu cere restart/redeploy/rebuild al core-ului sau shell-ului. Restartul deliberat apare exclusiv în proba de recuperare. Nu s-a testat mecanismul Liberty native ESA/DS; acesta nu este condiție funcțională și nu se selectează implicit.

Nu declarăm implementate capabilități în FluidWeb și nu marcăm manageri, engines sau Etapa 0 DONE pe baza unui PoC extern. Performanța, concurența reală, cleanup resurse, securitatea, package signing, revizii atomice integrate, contractele complete și distribuția Production rămân criterii de implementare. Frontend și backend trebuie integrate prin registrul real. Alegerea finală a librăriei independente de persistență (echivalent Java Morph Data) și contractele ei necesită proiectare separată; proiectul PHP actual nu se reutilizează ca runtime Java.

## Următorul increment

Adaptare installer și fundație Java conform [runtime](runtime-distribution.md) și [Etapa 0](foundation-plan.md). Păstrăm PostgreSQL, Nginx pe host, Bash/ANSI, topologia 3 servicii Development / 2 Production și release unic. Nu modificăm comportamentul funcțional al platformei și nu dezvoltăm manageri în installer.
