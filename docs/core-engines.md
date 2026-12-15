# Catalogul engines

Managerii administrează produsul; engines execută mecanismele tehnice. Limite logice, nu clase obligatorii.

| Engine | Responsabilitate | Proprietar țintă |
|---|---|---|
| [Model Engine](engines/model-engine.md) | Model relațional, contribuții, identități, proprietate | Morph Data |
| [Schema Engine](engines/schema-engine.md) | Plan și evoluție controlată a schemelor | Morph Data |
| [Query Engine](engines/query-engine.md) | Filtre, relații, agregări, paginare | Morph Data |
| [Record Engine](engines/record-engine.md) | Persistență explicită și relații | Morph Data |
| [Access Engine](engines/access-engine.md) | Evaluarea politicilor și restricții | FluidWeb |

Morph este o dependență viitoare, nu o bibliotecă integrată. Nu construim o a doua implementare paralelă în FluidWeb. Hostul deține politicile; Morph aplică restricțiile printr-un contract încă DRAFT. Managerii consumă engines prin servicii/adaptoare.
