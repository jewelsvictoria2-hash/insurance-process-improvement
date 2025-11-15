
(define-constant ERR_UNAUTHORIZED u401)
(define-constant ERR_INVALID_PROCESS u402)
(define-constant ERR_BOTTLENECK_NOT_FOUND u403)
(define-constant ERR_INVALID_METRIC u404)

(define-map processes
  { process-id: uint }
  {
    name: (string-ascii 100),
    owner: principal,
    current-duration: uint,
    status: (string-ascii 20),
    bottleneck-count: uint,
    automation-score: uint,
    created-at: uint
  }
)

(define-map bottlenecks
  { process-id: uint, bottleneck-id: uint }
  {
    severity: uint,
    description: (string-ascii 256),
    impact-hours: uint,
    automation-potential: uint
  }
)

(define-map optimization-recommendations
  { process-id: uint }
  {
    estimated-savings: uint,
    implementation-effort: uint,
    priority-level: uint
  }
)

(define-data-var next-process-id uint u1)
(define-data-var total-processes-optimized uint u0)

(define-public (register-process
  (name (string-ascii 100))
  (current-duration uint))
  (if (> current-duration u0)
    (let ((process-id (var-get next-process-id)))
      (begin
        (map-set processes
          { process-id: process-id }
          {
            name: name,
            owner: tx-sender,
            current-duration: current-duration,
            status: "analysis",
            bottleneck-count: u0,
            automation-score: u0,
            created-at: burn-block-height
          }
        )
        (var-set next-process-id (+ process-id u1))
        (ok process-id)
      )
    )
    (err ERR_INVALID_PROCESS)
  )
)

(define-public (identify-bottleneck
  (process-id uint)
  (bottleneck-id uint)
  (severity uint)
  (description (string-ascii 256))
  (impact-hours uint))
  (match (map-get? processes { process-id: process-id })
    process (if (is-eq (get owner process) tx-sender)
      (if (and (>= severity u1) (<= severity u5))
        (begin
          (map-set bottlenecks
            { process-id: process-id, bottleneck-id: bottleneck-id }
            {
              severity: severity,
              description: description,
              impact-hours: impact-hours,
              automation-potential: u0
            }
          )
          (map-set processes
            { process-id: process-id }
            (merge process { bottleneck-count: (+ (get bottleneck-count process) u1) })
          )
          (ok true)
        )
        (err ERR_INVALID_METRIC)
      )
      (err ERR_UNAUTHORIZED)
    )
    (err ERR_INVALID_PROCESS)
  )
)

(define-public (assess-automation-potential
  (process-id uint)
  (bottleneck-id uint)
  (potential uint))
  (match (map-get? processes { process-id: process-id })
    process (if (is-eq (get owner process) tx-sender)
      (match (map-get? bottlenecks { process-id: process-id, bottleneck-id: bottleneck-id })
        bottleneck (if (<= potential u100)
          (begin
            (map-set bottlenecks
              { process-id: process-id, bottleneck-id: bottleneck-id }
              (merge bottleneck { automation-potential: potential })
            )
            (ok true)
          )
          (err ERR_INVALID_METRIC)
        )
        (err ERR_BOTTLENECK_NOT_FOUND)
      )
      (err ERR_UNAUTHORIZED)
    )
    (err ERR_INVALID_PROCESS)
  )
)

(define-public (generate-recommendation
  (process-id uint)
  (estimated-savings uint)
  (implementation-effort uint)
  (priority-level uint))
  (match (map-get? processes { process-id: process-id })
    process (if (is-eq (get owner process) tx-sender)
      (if (and (>= priority-level u1) (<= priority-level u5))
        (begin
          (map-set optimization-recommendations
            { process-id: process-id }
            {
              estimated-savings: estimated-savings,
              implementation-effort: implementation-effort,
              priority-level: priority-level
            }
          )
          (map-set processes
            { process-id: process-id }
            (merge process { status: "recommended", automation-score: (/ estimated-savings (+ implementation-effort u1)) })
          )
          (ok true)
        )
        (err ERR_INVALID_METRIC)
      )
      (err ERR_UNAUTHORIZED)
    )
    (err ERR_INVALID_PROCESS)
  )
)

(define-public (mark-optimized (process-id uint))
  (match (map-get? processes { process-id: process-id })
    process (if (is-eq (get owner process) tx-sender)
      (begin
        (map-set processes
          { process-id: process-id }
          (merge process { status: "optimized" })
        )
        (var-set total-processes-optimized (+ (var-get total-processes-optimized) u1))
        (ok true)
      )
      (err ERR_UNAUTHORIZED)
    )
    (err ERR_INVALID_PROCESS)
  )
)

(define-read-only (get-process (process-id uint))
  (map-get? processes { process-id: process-id })
)

(define-read-only (get-bottleneck (process-id uint) (bottleneck-id uint))
  (map-get? bottlenecks { process-id: process-id, bottleneck-id: bottleneck-id })
)

(define-read-only (get-recommendation (process-id uint))
  (map-get? optimization-recommendations { process-id: process-id })
)

(define-read-only (get-optimized-count)
  (var-get total-processes-optimized)
)

