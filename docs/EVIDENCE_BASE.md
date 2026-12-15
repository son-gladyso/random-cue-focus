# Evidence base and claim boundaries

Last reviewed: 2026-10-28 (learning-workflow summary and source 22 added; earlier claim limits retained)

## Decision summary

The original product hypothesis—frequent random audible cues followed by a mandatory 10-second microbreak—was not supported strongly enough for a default experience. The upgrade uses a lower-interruption hypothesis: state a goal, receive an occasional optional check, record current state, and apply a prewritten recovery action after distraction.

No reviewed study directly validates Random Cue Focus, its 12–18-minute default, or an adaptive timer as a treatment or guaranteed productivity tool. The interval is a conservative, user-adjustable product heuristic, and nonessential checks can be disabled for the whole session. It should be changed or removed if product data shows burden without user-valued benefit. Off-task self-reports never cause more frequent checks; a high share of skipped, deferred, or timed-out checks may only reduce frequency.

## How the evidence relates to studying

The current app supports a small planning–monitoring–reflection loop around the learner's own materials. A concrete goal names what to read, solve, or explain; a user-written if–then plan names a next action after distraction; optional checks and local history make the session available for reflection. These are process supports. Reading, recalling, solving, and correcting remain the learner's work.

| Research | Experimental finding | Implemented connection | Inference limit |
| --- | --- | --- | --- |
| Gollwitzer & Sheeran (2006), source 6 | A meta-analysis of 94 independent tests found an average goal-attainment benefit from if–then plans. | Editable distraction trigger and next recovery action. | Settings and effects vary; retain the modern bias-robust qualification in source 16. This does not establish a benefit from random cues. |
| Harkin et al. (2016), source 22 | Across 138 randomized studies and 19,951 participants, interventions increasing progress monitoring improved goal attainment on average. | Optional goal checks, progress self-ratings, and local session review. | The interventions and outcomes differ from this app. The result does not establish better grades, retention, or an optimal check frequency. |
| Stothart et al. (2015), source 2 | Receiving phone notifications disrupted an attention-demanding task even without interacting with the phone. | Sound and notifications default off; checks are sparse, skippable, and can be disabled. | A design constraint, not evidence that the current interval is optimal or that all checks are harmless. |

**Product learning-outcome evidence: not yet available.** No trial has measured learning gains from Random Cue Focus. The local crossover is a protocol and an opt-in comparison mechanism, not a published result; timer duration and self-reported progress are not objective learning scores. Automated tests are engineering verification.

The current UI does not implement recall questions, answer correction, or scheduled review of learning content. The [learning-mode document](LEARNING_MODE_SPEC.md) is a specification, even where the data model already has learning-related fields. Retrieval and spacing papers below must not be presented as validation of a delivered learning mode.

A possible future study could compare equivalent learning tasks with and without the current goal-check workflow, using delayed retention and new transfer questions as well as interruption burden and time spent. Predefine allocation and scoring and report missing follow-up data. This evaluation has not been performed; it extends beyond the existing experience-comparison protocol and must not be reported as completed.

## Claim-to-feature matrix

| Evidence finding | Confidence for finding | Product decision | Remaining uncertainty |
|---|---:|---|---|
| Phone alerts alone can impair performance on an attention-demanding task. | Moderate; direct lab experiment | Notifications and foreground sound default off; prompts are skippable. | Effect size and tolerance vary across real work contexts. |
| Microbreaks more consistently improve vigor/reduce fatigue than cognitive task performance. | Moderate; meta-analysis with risk-of-bias limits | Removed guaranteed “brain reset” and performance language; the check does not pause focus time. | Longer breaks and specific activities may behave differently. |
| Brief goal deactivation/reactivation mitigated vigilance decline in one sustained-attention paradigm. | Low-to-moderate for this product; indirect lab evidence | Use sparse goal reorientation rather than enforced relaxation. | Does not establish an optimal consumer reminder frequency. |
| Resumption aids can improve accuracy and resumption lag after interruption. | Moderate; systematic review/meta-analysis of lab studies | Re-display the concrete session goal and an if–then recovery plan. | A short text goal is only one possible resumption aid. |
| Thought probes can measure mind wandering without necessarily improving task performance. | Moderate; direct lab evidence | Store responses as self-reports; never label them objective attention scores. | Probe frequency can influence reports and burden. |
| Thought-probe reactivity varies by task and field protocol. | Moderate; lab experiments plus EMA meta-analysis with high heterogeneity | Allow a whole session with zero checks; treat timeout/skip as burden, not failure. | No direct trial establishes an optimal timer-check frequency. |
| Implementation intentions improve goal attainment across heterogeneous studies, but modern bias-robust estimates are smaller than early estimates. | Moderate | Let the user write an explicit “if distraction, then next small action” plan. | Effects depend on a valued underlying goal; exact effects in this app and modern digital work are untested. |
| Retrieval practice and distributed practice improve learning under many conditions. | Moderate-to-high for learning interventions | Learning outcomes must require actual recall content and retention measurement; timer minutes are not learning. | Optimal spacing depends on retention interval and material. |
| Retrieval transfer is stronger for near changes than far transfer, and corrective feedback is heterogeneous. | Moderate | Require source verification/correction and delayed retention before marketing learning mode. | Immediate performance, confidence, and near transfer do not establish broad learning ability. |
| Self-regulated learning training produces small-to-moderate academic effects. | Moderate | Treat the timer as a scaffold for planning/monitoring, not the intervention itself. | More extensive training is generally stronger than a timer scaffold. |

## Primary and authoritative sources

1. Albulescu et al. (2022), “Give me a break! A systematic review and meta-analysis on the efficacy of micro-breaks for increasing well-being and performance.” *PLOS ONE*. [DOI](https://doi.org/10.1371/journal.pone.0272460)
2. Stothart, Mitchum, and Yehnert (2015), “The attentional cost of receiving a cell phone notification.” *Journal of Experimental Psychology: Human Perception and Performance*. [DOI](https://doi.org/10.1037/xhp0000100)
3. Ariga and Lleras (2011), “Brief and rare mental ‘breaks’ keep you focused.” *Cognition*. [DOI](https://doi.org/10.1016/j.cognition.2010.12.007)
4. Guo et al. (2021), “A systematic review and meta-analysis of interruption recovery support.” *Applied Ergonomics*. [DOI](https://doi.org/10.1016/j.apergo.2021.103506)
5. Wiemers and Redick (2019), “The influence of thought probes on performance.” *Psychonomic Bulletin & Review*. [DOI](https://doi.org/10.3758/s13423-018-1529-3)
6. Gollwitzer and Sheeran (2006), “Implementation intentions and goal achievement: A meta-analysis of effects and processes.” *Advances in Experimental Social Psychology*. [DOI](https://doi.org/10.1016/S0065-2601(06)38002-1)
7. Agarwal, Nunes, and Blunt (2021), “Retrieval practice consistently benefits student learning: a systematic review of applied research in schools and classrooms.” *Educational Psychology Review*. [DOI](https://doi.org/10.1007/s10648-020-09595-9)
8. Cepeda et al. (2006), “Distributed practice in verbal recall tasks: A review and quantitative synthesis.” *Psychological Bulletin*. [DOI](https://doi.org/10.1037/0033-2909.132.3.354)
9. Theobald (2021), “Self-regulated learning training programs enhance university students’ academic performance, self-regulated learning strategies, and motivation.” *Contemporary Educational Psychology*. [DOI](https://doi.org/10.1016/j.cedpsych.2021.101976)
10. Apple, “Asking permission to use notifications.” [Developer documentation](https://developer.apple.com/documentation/usernotifications/asking-permission-to-use-notifications)
11. Microsoft, “Toast notification UX guidance.” [Windows App Development documentation](https://learn.microsoft.com/en-us/windows/apps/design/shell/tiles-and-notifications/toast-ux-guidance)
12. Flutter, “Accessibility testing.” [Official documentation](https://docs.flutter.dev/ui/accessibility/accessibility-testing)
13. Kawashima, Hinuma, and Tanaka (2023), “Ecological momentary assessment of mind-wandering: meta-analysis and systematic review.” *Scientific Reports*. [Full text](https://www.nature.com/articles/s41598-023-29854-9)
14. Williams et al. (2021), “Compliance With Mobile Ecological Momentary Assessment…in Adults.” *JMIR*. [PubMed](https://pubmed.ncbi.nlm.nih.gov/33656451/)
15. W3C, “Understanding Success Criterion 2.2.4: Interruptions.” [Accessibility guidance](https://www.w3.org/WAI/WCAG22/Understanding/interruptions.html)
16. Sheeran, Listrom, and Gollwitzer (online 2024; issue publication 2025), “The when and how of planning: meta-analysis of implementation intentions.” [DOI](https://doi.org/10.1080/10463283.2024.2334563)
17. Yang et al. (2021), “Testing (quizzing) boosts classroom learning: a systematic and meta-analytic review.” [PubMed](https://pubmed.ncbi.nlm.nih.gov/33683913/)
18. Rowland (2014), “The effect of testing versus restudy on retention: a meta-analytic review.” [PubMed](https://pubmed.ncbi.nlm.nih.gov/25150680/)
19. Roediger and Karpicke (2006), “Test-enhanced learning.” [PubMed](https://pubmed.ncbi.nlm.nih.gov/16507066/)
20. Pan and Rickard (2018), “Transfer of test-enhanced learning: meta-analytic review and synthesis.” [DOI](https://doi.org/10.1037/bul0000151)
21. Wisniewski, Zierer, and Hattie (2020), “The power of feedback revisited.” [Full text](https://pmc.ncbi.nlm.nih.gov/articles/PMC6987456/)
22. Harkin et al. (2016), “Does monitoring goal progress promote goal attainment? A meta-analysis of the experimental evidence.” *Psychological Bulletin, 142*(2), 198–229. [DOI](https://doi.org/10.1037/bul0000025). [PubMed abstract](https://pubmed.ncbi.nlm.nih.gov/26479070/).

## Explicit exclusions

The product and documentation must not use “left-brain/right-brain learner,” fixed learning styles, “dopamine detox/reset,” subconscious programming, clinical treatment, or guaranteed focus/learning claims. Marketing screenshots and store copy are governed by the same boundary.

## Research limitations

- Most direct evidence comes from laboratory tasks, education settings, or interventions that differ materially from this app.
- Several syntheses include heterogeneous designs and risk-of-bias concerns.
- Self-report can be useful for reflection but is not an objective measure of attention.
- A check can alter the state it asks about; response logs are not passive ground truth.
- Classroom retrieval evidence does not validate a timer-only “learning mode,” and broad or far-transfer claims remain out of scope.
- Absence of direct evidence is not evidence of no effect; it requires restrained claims and product evaluation.
- This review is not a medical or educational prescription and should be refreshed before claims or defaults materially change.
