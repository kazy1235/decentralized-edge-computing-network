
;; Computing Power Monetizer Contract
;; Enable device owners to monetize unused computing power, calculate fair compensation rates,
;; track resource usage, manage payment distribution, and incentivize edge network participation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-already-exists (err u204))
(define-constant err-insufficient-balance (err u205))
(define-constant err-invalid-rate (err u206))
(define-constant err-payment-failed (err u207))
(define-constant err-device-offline (err u208))
(define-constant err-below-minimum (err u209))

;; Data Variables
(define-data-var next-device-id uint u1)
(define-data-var next-payment-id uint u1)
(define-data-var next-reward-pool-id uint u1)
(define-data-var base-rate uint u1000) ;; Base rate in ustx per GFLOP-hour
(define-data-var minimum-payout uint u100000) ;; Minimum payout threshold
(define-data-var network-bonus-multiplier uint u110) ;; 10% bonus for network participation

;; Data Maps
(define-map RegisteredDevices
    { device-id: uint }
    {
        owner: principal,
        device-name: (string-ascii 128),
        device-type: (string-ascii 64), ;; "smartphone", "laptop", "desktop", "server", "iot-device"
        cpu-specs: (string-ascii 256),
        gpu-specs: (optional (string-ascii 256)),
        memory-gb: uint,
        storage-gb: uint,
        network-type: (string-ascii 32), ;; "wifi", "ethernet", "5g", "fiber"
        compute-power: uint, ;; GFLOPS
        availability-hours: uint, ;; hours per day available
        location: (string-ascii 128),
        hourly-rate: uint, ;; ustx per hour
        status: (string-ascii 32), ;; "active", "idle", "offline", "maintenance"
        total-earnings: uint,
        reputation-score: uint, ;; 1-100
        uptime-percentage: uint,
        last-active: uint,
        registered-at: uint
    }
)

(define-map ResourceUsage
    { device-id: uint, session-id: uint }
    {
        task-requester: principal,
        usage-type: (string-ascii 128), ;; "cpu-intensive", "gpu-compute", "storage", "bandwidth"
        resources-consumed: uint, ;; GFLOP-hours or GB-hours
        duration: uint, ;; seconds
        performance-score: uint, ;; 1-100
        energy-consumed: uint, ;; estimated kWh
        session-start: uint,
        session-end: (optional uint)
    }
)

(define-map PaymentRecords
    { payment-id: uint }
    {
        device-id: uint,
        owner: principal,
        amount: uint,
        payment-type: (string-ascii 64), ;; "usage", "bonus", "referral", "penalty-refund"
        period-start: uint,
        period-end: uint,
        resources-provided: uint,
        efficiency-bonus: uint,
        network-bonus: uint,
        total-payout: uint,
        payment-timestamp: uint
    }
)

(define-map MarketPricing
    { resource-type: (string-ascii 64), location: (string-ascii 128) }
    {
        base-price: uint, ;; ustx per unit
        demand-multiplier: uint, ;; percentage (100 = no change)
        supply-multiplier: uint, ;; percentage (100 = no change)
        peak-hour-bonus: uint, ;; additional percentage for peak hours
        last-updated: uint
    }
)

(define-map NetworkIncentives
    { device-id: uint }
    {
        participation-days: uint,
        reliability-score: uint, ;; 1-100
        referrals-made: uint,
        network-contribution: uint, ;; weighted score
        bonus-multiplier: uint, ;; percentage bonus on earnings
        streak-days: uint, ;; consecutive days of participation
        tier-level: uint ;; 1-5 (platinum, gold, silver, bronze, basic)
    }
)

(define-map RewardPools
    { pool-id: uint }
    {
        pool-name: (string-ascii 128),
        total-fund: uint,
        distributed-amount: uint,
        eligible-devices: uint,
        reward-type: (string-ascii 64), ;; "performance", "uptime", "efficiency", "referral"
        distribution-criteria: (string-ascii 512),
        pool-start: uint,
        pool-end: uint,
        active: bool
    }
)

(define-map UserEarningsHistory
    { owner: principal, period: uint }
    {
        total-earned: uint,
        base-earnings: uint,
        bonus-earnings: uint,
        device-count: uint,
        total-hours: uint,
        average-performance: uint,
        period-start: uint,
        period-end: uint
    }
)

(define-map DevicePerformanceMetrics
    { device-id: uint }
    {
        total-sessions: uint,
        successful-sessions: uint,
        average-performance: uint,
        total-compute-hours: uint,
        total-energy-consumed: uint,
        efficiency-rating: uint, ;; GFLOPS per kWh
        failure-count: uint,
        last-maintenance: uint
    }
)

;; Public Functions

;; Register device for monetization
(define-public (register-device
    (device-name (string-ascii 128))
    (device-type (string-ascii 64))
    (cpu-specs (string-ascii 256))
    (gpu-specs (optional (string-ascii 256)))
    (memory-gb uint)
    (storage-gb uint)
    (network-type (string-ascii 32))
    (compute-power uint)
    (availability-hours uint)
    (location (string-ascii 128))
    (hourly-rate uint)
  )
  (let (
    (device-id (var-get next-device-id))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
  )
    (asserts! (> (len device-name) u0) err-invalid-input)
    (asserts! (> compute-power u0) err-invalid-input)
    (asserts! (and (> availability-hours u0) (<= availability-hours u24)) err-invalid-input)
    (asserts! (> hourly-rate u0) err-invalid-input)
    
    (map-set RegisteredDevices
      { device-id: device-id }
      {
        owner: tx-sender,
        device-name: device-name,
        device-type: device-type,
        cpu-specs: cpu-specs,
        gpu-specs: gpu-specs,
        memory-gb: memory-gb,
        storage-gb: storage-gb,
        network-type: network-type,
        compute-power: compute-power,
        availability-hours: availability-hours,
        location: location,
        hourly-rate: hourly-rate,
        status: "active",
        total-earnings: u0,
        reputation-score: u75, ;; Starting reputation
        uptime-percentage: u100,
        last-active: current-time,
        registered-at: current-time
      }
    )
    
    ;; Initialize performance metrics
    (map-set DevicePerformanceMetrics
      { device-id: device-id }
      {
        total-sessions: u0,
        successful-sessions: u0,
        average-performance: u75,
        total-compute-hours: u0,
        total-energy-consumed: u0,
        efficiency-rating: u100,
        failure-count: u0,
        last-maintenance: current-time
      }
    )
    
    ;; Initialize network incentives
    (map-set NetworkIncentives
      { device-id: device-id }
      {
        participation-days: u0,
        reliability-score: u75,
        referrals-made: u0,
        network-contribution: u0,
        bonus-multiplier: (var-get network-bonus-multiplier),
        streak-days: u0,
        tier-level: u1 ;; Basic tier
      }
    )
    
    (var-set next-device-id (+ device-id u1))
    (ok device-id)
  )
)

;; Record resource usage session
(define-public (record-usage-session
    (device-id uint)
    (session-id uint)
    (task-requester principal)
    (usage-type (string-ascii 128))
    (resources-consumed uint)
    (duration uint)
    (performance-score uint)
    (energy-consumed uint)
  )
  (let (
    (device (unwrap! (map-get? RegisteredDevices { device-id: device-id }) err-not-found))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
  )
    (asserts! (is-eq (get owner device) tx-sender) err-unauthorized)
    (asserts! (> duration u0) err-invalid-input)
    (asserts! (and (>= performance-score u1) (<= performance-score u100)) err-invalid-input)
    
    (map-set ResourceUsage
      { device-id: device-id, session-id: session-id }
      {
        task-requester: task-requester,
        usage-type: usage-type,
        resources-consumed: resources-consumed,
        duration: duration,
        performance-score: performance-score,
        energy-consumed: energy-consumed,
        session-start: (- current-time duration),
        session-end: (some current-time)
      }
    )
    
    ;; Update device performance metrics
    (let (
      (metrics (unwrap! (map-get? DevicePerformanceMetrics { device-id: device-id }) err-not-found))
      (compute-hours (/ duration u3600)) ;; Convert seconds to hours
    )
      (map-set DevicePerformanceMetrics
        { device-id: device-id }
        (merge metrics {
          total-sessions: (+ (get total-sessions metrics) u1),
          successful-sessions: (+ (get successful-sessions metrics) u1),
          total-compute-hours: (+ (get total-compute-hours metrics) compute-hours),
          total-energy-consumed: (+ (get total-energy-consumed metrics) energy-consumed)
        })
      )
    )
    
    ;; Update device status and last active time
    (map-set RegisteredDevices
      { device-id: device-id }
      (merge device {
        last-active: current-time,
        status: "active"
      })
    )
    
    (ok true)
  )
)

;; Process payment for device owner
(define-public (process-payment
    (device-id uint)
    (period-start uint)
    (period-end uint)
    (resources-provided uint)
  )
  (let (
    (device (unwrap! (map-get? RegisteredDevices { device-id: device-id }) err-not-found))
    (incentives (unwrap! (map-get? NetworkIncentives { device-id: device-id }) err-not-found))
    (payment-id (var-get next-payment-id))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
    (base-earnings (* resources-provided (var-get base-rate)))
    (efficiency-bonus (/ (* base-earnings (get reputation-score device)) u100))
    (network-bonus (/ (* base-earnings (get bonus-multiplier incentives)) u100))
    (total-payout (+ base-earnings efficiency-bonus network-bonus))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only) ;; Only admin can process payments
    (asserts! (> resources-provided u0) err-invalid-input)
    (asserts! (>= total-payout (var-get minimum-payout)) err-below-minimum)
    
    ;; Transfer payment to device owner
    (try! (stx-transfer? total-payout (as-contract tx-sender) (get owner device)))
    
    ;; Record payment
    (map-set PaymentRecords
      { payment-id: payment-id }
      {
        device-id: device-id,
        owner: (get owner device),
        amount: base-earnings,
        payment-type: "usage",
        period-start: period-start,
        period-end: period-end,
        resources-provided: resources-provided,
        efficiency-bonus: efficiency-bonus,
        network-bonus: network-bonus,
        total-payout: total-payout,
        payment-timestamp: current-time
      }
    )
    
    ;; Update device total earnings
    (map-set RegisteredDevices
      { device-id: device-id }
      (merge device {
        total-earnings: (+ (get total-earnings device) total-payout)
      })
    )
    
    (var-set next-payment-id (+ payment-id u1))
    (ok payment-id)
  )
)

;; Update market pricing for resource type and location
(define-public (update-market-pricing
    (resource-type (string-ascii 64))
    (location (string-ascii 128))
    (base-price uint)
    (demand-multiplier uint)
    (supply-multiplier uint)
    (peak-hour-bonus uint)
  )
  (let (
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> base-price u0) err-invalid-input)
    
    (map-set MarketPricing
      { resource-type: resource-type, location: location }
      {
        base-price: base-price,
        demand-multiplier: demand-multiplier,
        supply-multiplier: supply-multiplier,
        peak-hour-bonus: peak-hour-bonus,
        last-updated: current-time
      }
    )
    
    (ok true)
  )
)

;; Update device status and performance
(define-public (update-device-status
    (device-id uint)
    (new-status (string-ascii 32))
    (performance-update uint)
  )
  (let (
    (device (unwrap! (map-get? RegisteredDevices { device-id: device-id }) err-not-found))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
  )
    (asserts! (is-eq (get owner device) tx-sender) err-unauthorized)
    (asserts! (<= performance-update u100) err-invalid-input)
    
    (map-set RegisteredDevices
      { device-id: device-id }
      (merge device {
        status: new-status,
        reputation-score: performance-update,
        last-active: current-time
      })
    )
    
    (ok true)
  )
)

;; Claim accumulated rewards
(define-public (claim-rewards (device-id uint))
  (let (
    (device (unwrap! (map-get? RegisteredDevices { device-id: device-id }) err-not-found))
    (incentives (unwrap! (map-get? NetworkIncentives { device-id: device-id }) err-not-found))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
    (reward-amount (calculate-pending-rewards device-id))
  )
    (asserts! (is-eq (get owner device) tx-sender) err-unauthorized)
    (asserts! (> reward-amount u0) err-insufficient-balance)
    (asserts! (>= reward-amount (var-get minimum-payout)) err-below-minimum)
    
    ;; Transfer rewards
    (try! (stx-transfer? reward-amount (as-contract tx-sender) tx-sender))
    
    ;; Reset claimable rewards (implementation would track this)
    (ok reward-amount)
  )
)

;; Read-only functions

;; Get device details
(define-read-only (get-device (device-id uint))
  (map-get? RegisteredDevices { device-id: device-id })
)

;; Get resource usage details
(define-read-only (get-usage-session (device-id uint) (session-id uint))
  (map-get? ResourceUsage { device-id: device-id, session-id: session-id })
)

;; Get payment record
(define-read-only (get-payment-record (payment-id uint))
  (map-get? PaymentRecords { payment-id: payment-id })
)

;; Get market pricing
(define-read-only (get-market-pricing (resource-type (string-ascii 64)) (location (string-ascii 128)))
  (map-get? MarketPricing { resource-type: resource-type, location: location })
)

;; Get network incentives
(define-read-only (get-network-incentives (device-id uint))
  (map-get? NetworkIncentives { device-id: device-id })
)

;; Get device performance metrics
(define-read-only (get-device-performance (device-id uint))
  (map-get? DevicePerformanceMetrics { device-id: device-id })
)

;; Calculate fair compensation rate
(define-read-only (calculate-compensation-rate
    (device-id uint)
    (resource-type (string-ascii 64))
    (location (string-ascii 128))
  )
  (let (
    (device (map-get? RegisteredDevices { device-id: device-id }))
    (pricing (map-get? MarketPricing { resource-type: resource-type, location: location }))
    (incentives (map-get? NetworkIncentives { device-id: device-id }))
  )
    (match device
      device-data
        (match pricing
          pricing-data
            (match incentives
              incentives-data
                (let (
                  (current-base-rate (get base-price pricing-data))
                  (reputation-multiplier (/ (get reputation-score device-data) u100))
                  (network-multiplier (/ (get bonus-multiplier incentives-data) u100))
                  (final-rate (* current-base-rate (* reputation-multiplier network-multiplier)))
                )
                  {
                    base-rate: current-base-rate,
                    reputation-bonus: (- reputation-multiplier u100),
                    network-bonus: (- network-multiplier u100),
                    final-rate: final-rate
                  }
                )
              { base-rate: u0, reputation-bonus: u0, network-bonus: u0, final-rate: u0 }
            )
          { base-rate: u0, reputation-bonus: u0, network-bonus: u0, final-rate: u0 }
        )
      { base-rate: u0, reputation-bonus: u0, network-bonus: u0, final-rate: u0 }
    )
  )
)

;; Calculate pending rewards for device
(define-read-only (calculate-pending-rewards (device-id uint))
  (let (
    (device (map-get? RegisteredDevices { device-id: device-id }))
    (incentives (map-get? NetworkIncentives { device-id: device-id }))
  )
    (match device
      device-data
        (match incentives
          incentives-data
            ;; Simplified calculation - in reality would be more complex
            (+ 
              (* (get participation-days incentives-data) u1000)
              (* (get reliability-score incentives-data) u500)
              (* (get referrals-made incentives-data) u2000)
            )
          u0
        )
      u0
    )
  )
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-devices: (- (var-get next-device-id) u1),
    total-payments: (- (var-get next-payment-id) u1),
    base-rate: (var-get base-rate),
    minimum-payout: (var-get minimum-payout),
    network-bonus: (var-get network-bonus-multiplier)
  }
)

;; Admin functions

;; Update base compensation rate
(define-public (update-base-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-rate u0) err-invalid-input)
    (var-set base-rate new-rate)
    (ok true)
  )
)

;; Update minimum payout threshold
(define-public (update-minimum-payout (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-minimum u0) err-invalid-input)
    (var-set minimum-payout new-minimum)
    (ok true)
  )
)

;; Update network bonus multiplier
(define-public (update-network-bonus (new-multiplier uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= new-multiplier u100) err-invalid-input) ;; Minimum 100% (no bonus)
    (var-set network-bonus-multiplier new-multiplier)
    (ok true)
  )
)

