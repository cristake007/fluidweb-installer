# Catalogul engines

Managerii administrează produsul; engines execută mecanismele tehnice. Limite logice, nu clase obligatorii.

| Engine | Responsabilitate | Proprietar țintă |
|---|---|---|
| [Model Engine](engines/model-engine.md) | Model relațional, contribuții, identități, proprietate | Morph Data — echivalent Java independent |
| [Schema Engine](engines/schema-engine.md) | Plan și evoluție controlată a schemelor | Morph Data — echivalent Java independent |
| [Query Engine](engines/query-engine.md) | Filtre, relații, agregări, paginare | Morph Data — echivalent Java independent |
| [Record Engine](engines/record-engine.md) | Persistență explicită și relații | Morph Data — echivalent Java independent |
| [Access Engine](engines/access-engine.md) | Evaluarea politicilor și restricții | FluidWeb |

Echivalentul Java al Morph Data este o dependență viitoare, nu o bibliotecă integrată. Proiectul PHP actual nu este runtime-ul țintă. Nu construim o a doua implementare paralelă în FluidWeb. Hostul deține politicile; Morph aplică restricțiile printr-un contract încă DRAFT. Managerii consumă engines prin servicii/adaptoare. Probele jOOQ și contractele de acces sunt documentate în [java-feasibility.md](java-feasibility.md); implementarea rămâne DRAFT.
