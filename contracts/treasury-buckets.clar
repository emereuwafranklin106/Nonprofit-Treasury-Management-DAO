(define-constant ERR_BUCKET_NOT_FOUND (err u200))
(define-constant ERR_INVALID_PERCENTAGE (err u201))
(define-constant ERR_INSUFFICIENT_BUCKET_FUNDS (err u202))
(define-constant ERR_REBALANCE_IN_PROGRESS (err u203))

(define-constant BUCKET_EMERGENCY u1)
(define-constant BUCKET_OPERATIONAL u2)
(define-constant BUCKET_GROWTH u3)
(define-constant BUCKET_RESERVES u4)

(define-data-var emergency-percentage uint u25)
(define-data-var operational-percentage uint u40)
(define-data-var growth-percentage uint u20)
(define-data-var reserves-percentage uint u15)
(define-data-var last-rebalance-height uint u0)
(define-data-var rebalance-threshold uint u5)

(define-map bucket-balances
  uint
  { amount: uint, last-updated: uint, transactions: uint }
)

(define-map bucket-configurations
  uint
  { name: (string-ascii 20), target-percentage: uint, min-threshold: uint, max-threshold: uint }
)

(define-private (initialize-buckets)
  (begin
    (map-set bucket-configurations BUCKET_EMERGENCY
      { name: "Emergency", target-percentage: u25, min-threshold: u20, max-threshold: u30 })
    (map-set bucket-configurations BUCKET_OPERATIONAL
      { name: "Operational", target-percentage: u40, min-threshold: u35, max-threshold: u45 })
    (map-set bucket-configurations BUCKET_GROWTH
      { name: "Growth", target-percentage: u20, min-threshold: u15, max-threshold: u25 })
    (map-set bucket-configurations BUCKET_RESERVES
      { name: "Reserves", target-percentage: u15, min-threshold: u10, max-threshold: u20 })
    (map-set bucket-balances BUCKET_EMERGENCY { amount: u0, last-updated: u0, transactions: u0 })
    (map-set bucket-balances BUCKET_OPERATIONAL { amount: u0, last-updated: u0, transactions: u0 })
    (map-set bucket-balances BUCKET_GROWTH { amount: u0, last-updated: u0, transactions: u0 })
    (map-set bucket-balances BUCKET_RESERVES { amount: u0, last-updated: u0, transactions: u0 })
  )
)

(define-private (calculate-bucket-allocation (total-treasury uint) (bucket-percentage uint))
  (/ (* total-treasury bucket-percentage) u100)
)

(define-private (get-bucket-current-percentage (bucket-id uint) (total-treasury uint))
  (let
    (
      (bucket-info (unwrap-panic (map-get? bucket-balances bucket-id)))
      (bucket-amount (get amount bucket-info))
    )
    (if (> total-treasury u0)
      (/ (* bucket-amount u100) total-treasury)
      u0
    )
  )
)

(define-public (allocate-to-buckets (treasury-amount uint))
  (let
    (
      (emergency-target (calculate-bucket-allocation treasury-amount (var-get emergency-percentage)))
      (operational-target (calculate-bucket-allocation treasury-amount (var-get operational-percentage)))
      (growth-target (calculate-bucket-allocation treasury-amount (var-get growth-percentage)))
      (reserves-target (calculate-bucket-allocation treasury-amount (var-get reserves-percentage)))
    )
    (map-set bucket-balances BUCKET_EMERGENCY 
      (merge (unwrap-panic (map-get? bucket-balances BUCKET_EMERGENCY))
             { amount: emergency-target, last-updated: stacks-block-height, 
               transactions: (+ u1 (get transactions (unwrap-panic (map-get? bucket-balances BUCKET_EMERGENCY)))) }))
    (map-set bucket-balances BUCKET_OPERATIONAL 
      (merge (unwrap-panic (map-get? bucket-balances BUCKET_OPERATIONAL))
             { amount: operational-target, last-updated: stacks-block-height,
               transactions: (+ u1 (get transactions (unwrap-panic (map-get? bucket-balances BUCKET_OPERATIONAL)))) }))
    (map-set bucket-balances BUCKET_GROWTH 
      (merge (unwrap-panic (map-get? bucket-balances BUCKET_GROWTH))
             { amount: growth-target, last-updated: stacks-block-height,
               transactions: (+ u1 (get transactions (unwrap-panic (map-get? bucket-balances BUCKET_GROWTH)))) }))
    (map-set bucket-balances BUCKET_RESERVES 
      (merge (unwrap-panic (map-get? bucket-balances BUCKET_RESERVES))
             { amount: reserves-target, last-updated: stacks-block-height,
               transactions: (+ u1 (get transactions (unwrap-panic (map-get? bucket-balances BUCKET_RESERVES)))) }))
    (var-set last-rebalance-height stacks-block-height)
    (ok true)
  )
)

(define-public (rebalance-buckets (current-treasury uint))
  (let
    (
      (blocks-since-last (- stacks-block-height (var-get last-rebalance-height)))
      (threshold (var-get rebalance-threshold))
    )
    (asserts! (>= blocks-since-last u10) ERR_REBALANCE_IN_PROGRESS)
    
    (unwrap! (allocate-to-buckets current-treasury) ERR_REBALANCE_IN_PROGRESS)
    (ok { rebalanced: true, treasury-amount: current-treasury, height: stacks-block-height })
  )
)

(define-public (transfer-between-buckets (from-bucket uint) (to-bucket uint) (amount uint))
  (let
    (
      (from-info (unwrap! (map-get? bucket-balances from-bucket) ERR_BUCKET_NOT_FOUND))
      (to-info (unwrap! (map-get? bucket-balances to-bucket) ERR_BUCKET_NOT_FOUND))
    )
    (asserts! (>= (get amount from-info) amount) ERR_INSUFFICIENT_BUCKET_FUNDS)
    
    (map-set bucket-balances from-bucket
      (merge from-info { 
        amount: (- (get amount from-info) amount),
        last-updated: stacks-block-height,
        transactions: (+ (get transactions from-info) u1)
      }))
    (map-set bucket-balances to-bucket
      (merge to-info { 
        amount: (+ (get amount to-info) amount),
        last-updated: stacks-block-height,
        transactions: (+ (get transactions to-info) u1)
      }))
    (ok { transferred: amount, from: from-bucket, to: to-bucket })
  )
)

(define-read-only (get-bucket-balance (bucket-id uint))
  (map-get? bucket-balances bucket-id)
)

(define-read-only (get-bucket-configuration (bucket-id uint))
  (map-get? bucket-configurations bucket-id)
)

(define-read-only (get-all-bucket-balances)
  (let
    (
      (emergency (unwrap-panic (map-get? bucket-balances BUCKET_EMERGENCY)))
      (operational (unwrap-panic (map-get? bucket-balances BUCKET_OPERATIONAL)))
      (growth (unwrap-panic (map-get? bucket-balances BUCKET_GROWTH)))
      (reserves (unwrap-panic (map-get? bucket-balances BUCKET_RESERVES)))
      (total (+ (+ (get amount emergency) (get amount operational)) 
                (+ (get amount growth) (get amount reserves))))
    )
    {
      emergency-amount: (get amount emergency),
      operational-amount: (get amount operational),
      growth-amount: (get amount growth),
      reserves-amount: (get amount reserves),
      total-allocated: total,
      last-rebalance: (var-get last-rebalance-height)
    }
  )
)

(define-read-only (get-bucket-health-report (total-treasury uint))
  (let
    (
      (emergency-pct (get-bucket-current-percentage BUCKET_EMERGENCY total-treasury))
      (operational-pct (get-bucket-current-percentage BUCKET_OPERATIONAL total-treasury))
      (growth-pct (get-bucket-current-percentage BUCKET_GROWTH total-treasury))
      (reserves-pct (get-bucket-current-percentage BUCKET_RESERVES total-treasury))
      (emergency-config (unwrap-panic (map-get? bucket-configurations BUCKET_EMERGENCY)))
      (operational-config (unwrap-panic (map-get? bucket-configurations BUCKET_OPERATIONAL)))
    )
    {
      emergency-health: (and (>= emergency-pct (get min-threshold emergency-config)) 
                            (<= emergency-pct (get max-threshold emergency-config))),
      operational-health: (and (>= operational-pct (get min-threshold operational-config)) 
                              (<= operational-pct (get max-threshold operational-config))),
      needs-rebalancing: (or (< emergency-pct u20) (> operational-pct u50)),
      total-treasury: total-treasury
    }
  )
)

