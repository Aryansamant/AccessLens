
# AccessLens — AI Evaluation and Performance

## 1. Objective

The evaluation framework was developed to measure the
accuracy, retrieval quality, grounding behavior, and
computational performance of AccessLens.

The objective is to identify measurable engineering
improvements while understanding the limitations of
on-device AI systems.

## 2. Experimental Setup

Device: iPhone 16 Plus

Operating system: iOS 26.5

Evaluation date: December 17, 2026

Datasets:

- aurora-rag-v1
- synthetic-ocr-v1

The document intelligence evaluation consisted of
nine questions, including factual questions,
a conversational follow-up, and two questions
whose answers were unavailable in the source document.

Each AI configuration was evaluated once on this
small synthetic dataset.

## 3. Evaluation Methodology

Expected answers were compared with generated answers.

Strict correctness required an appropriate answer
and acceptable source attribution where applicable.

Retrieval metrics were evaluated on the seven
answerable questions with annotated source pages.

The exported AI grades were initially marked
"Not reviewed". Correctness and unsupported-claim
counts were assigned through manual review.

## 4. Baseline vs Grounding-Optimized Results

| Metric | Baseline | Optimized |
|---|---:|---:|
| Strict correctness | 7/9 | 7/9 |
| Strict accuracy | 77.8% | 77.8% |
| Unsupported claim cases | 2/9 | 0/9 |
| Unsupported claim rate | 22.2% | 0% observed |
| Answerable questions correct | 5/7 | 6/7 |
| Correct handling of unanswerable questions | 2/2 | 1/2 |
| Mean retrieval precision | 43.8% | 43.8% |
| Recall@5 | 100% | 100% |
| Mean Reciprocal Rank | 1.00 | 1.00 |

These results demonstrate a change in observed
grounding behavior, but do not establish a
general zero-hallucination rate or guarantee
that the optimized system is more accurate.

## 5. Grounding Improvement

The baseline generated an incorrect testing-expense
amount and an additional source attribution not
supported by the annotated source page.

The optimized system avoided these unsupported
claims but introduced two other failure cases:

- Abstained on an answerable budget question.
- Returned a related but irrelevant fact when
  asked for the name of the project leader.

This demonstrates that evidence validation alone
does not guarantee relevance or completeness.

## 6. AI Latency Results

| Metric | Baseline | Optimized |
|---|---:|---:|
| Mean retrieval latency | 160.16 ms | 185.92 ms |
| Retrieval after first query, mean | 5.46 ms | 5.77 ms |
| Mean generation latency | 965.28 ms | 1371.37 ms |
| Generation P95 | 2398.04 ms | 3240.00 ms |

Generation P95 uses the nearest-rank method.
With nine samples per configuration, it equals
the maximum observed generation latency.

The first retrieval was substantially slower
than subsequent retrieval operations.

The grounding-optimized configuration increased
average generation latency while reducing the
number of unsupported claims observed in this test.

## 7. OCR Evaluation

The OCR evaluation used three synthetic
text images representing different conditions.

| Test | Character Error Rate | Latency |
|---|---:|---:|
| Large text | 0% | 1351.98 ms |
| Small text | 0% | 141.18 ms |
| Low-contrast text | 0% | 142.75 ms |
| Mean | 0% | 545.30 ms |

All three extracted texts matched their
respective expected text.

These measurements do not establish OCR accuracy
for handwritten text, arbitrary photographs,
or representative real-world documents.

## 8. Camera Benchmark

The camera benchmark displayed the following
measurements from a 30-sample run.

| Metric | Observed Result |
|---|---:|
| Samples | 30 |
| Mean processing latency | 11.88 ms |
| P95 processing latency | 12.63 ms |
| Observed processing frequency | 3.73 Hz |
| Initial memory | 48.94 MiB |
| Final memory | 49.50 MiB |
| Thermal state | Nominal |

The processing frequency was intentionally
limited to approximately four detections per second.

The reported processing latency is distinct
from complete end-to-end camera response time.

The camera results were recorded from the
benchmark display rather than a raw camera CSV.

No independently labeled object-detection accuracy
evaluation was performed for this report.

## 9. Engineering Trade-offs

The evaluation identified several important trade-offs:

- Grounding validation versus generation latency.
- Strict validation versus useful answer coverage.
- Retrieval recall versus retrieval precision.
- Detection frequency versus computational load.
- Accessibility feedback versus interaction complexity.

These trade-offs inform future AccessLens development.

## 10. Limitations

- Small synthetic evaluation datasets.
- One AI evaluation run per version.
- Limited physical-device performance testing.
- Manual answer grading.
- No representative accessibility user study.
- No comprehensive object-detection accuracy benchmark.
- Grounding validation cannot guarantee answer relevance.

The fictional accuracy figures in the Project Aurora
test document are not measurements of AccessLens.

## 11. Future Evaluation

Future improvements should include:

- Larger and more diverse document datasets.
- Repeated cold-start and subsequent-query benchmarks.
- Automated answer relevance checks.
- Independent evaluation of grounding behavior.
- Labeled real-world object-detection datasets.
- Longer memory, battery, and thermal tests.
- Accessibility usability studies.

## 12. Conclusion

AccessLens demonstrates the feasibility of integrating
on-device AI, computer vision, document retrieval,
and accessibility into a native iOS prototype.

The preliminary results provide useful engineering
evidence while establishing opportunities for
further performance and reliability improvements.

## Author

Aryan Samant

M.S. Data Science
University at Buffalo

