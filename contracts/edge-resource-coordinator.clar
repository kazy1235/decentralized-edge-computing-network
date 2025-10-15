
;; Edge Resource Coordinator Contract
;; Coordinate distributed edge computing resources, manage workload distribution, optimize latency performance,
;; allocate processing capacity, and ensure efficient edge network operations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-insufficient-payment (err u105))
(define-constant err-node-offline (err u106))
(define-constant err-capacity-exceeded (err u107))
(define-constant err-sla-violation (err u108))
(define-constant err-task-failed (err u109))

;; Data Variables
(define-data-var next-node-id uint u1)
(define-data-var next-task-id uint u1)
(define-data-var next-workload-id uint u1)
(define-data-var platform-fee uint u25) ;; 0.25%
(define-data-var min-latency-threshold uint u10) ;; 10ms

;; Data Maps
(define-map EdgeNodes
    { node-id: uint }
    {
        operator: principal,
        location: (string-ascii 128),
        node-type: (string-ascii 64), ;; "gpu", "cpu", "fpga", "hybrid"
        cpu-cores: uint,
        memory-gb: uint,
        storage-gb: uint,
        network-speed: uint, ;; Mbps
        compute-capacity: uint, ;; GFLOPS
        available-capacity: uint,
        status: (string-ascii 32), ;; "active", "maintenance", "offline"
        uptime-percentage: uint,
        reputation-score: uint, ;; 1-100
        hourly-rate: uint, ;; ustx per hour
        total-tasks-completed: uint,
        last-heartbeat: uint,
        created-at: uint
    }
)

(define-map Tasks
    { task-id: uint }
    {
        requester: principal,
        task-type: (string-ascii 128), ;; "iot-processing", "analytics", "ml-inference", "rendering"
        requirements: (string-ascii 512),
        priority: uint, ;; 1-5 (5 = highest)
        max-latency: uint, ;; milliseconds
        estimated-duration: uint, ;; seconds
        compute-requirements: uint, ;; GFLOPS needed
        memory-requirements: uint, ;; GB needed
        budget: uint, ;; maximum ustx willing to pay
        status: (string-ascii 32), ;; "pending", "assigned", "running", "completed", "failed"
        assigned-node: (optional uint),
        actual-latency: (optional uint),
        completion-time: (optional uint),
        created-at: uint
    }
)

(define-map WorkloadDistribution
    { workload-id: uint }
    {
        task-id: uint,
        primary-node: uint,
        backup-nodes: (list 3 uint),
        load-balancing-strategy: (string-ascii 64), ;; "round-robin", "least-loaded", "geographic"
        distribution-timestamp: uint,
        expected-completion: uint
    }
)

(define-map NodePerformanceMetrics
    { node-id: uint }
    {
        average-latency: uint, ;; milliseconds
        success-rate: uint, ;; percentage
        error-count: uint,
        total-compute-hours: uint,
        revenue-earned: uint,
        last-performance-update: uint,
        sla-compliance: uint ;; percentage
    }
)

(define-map TaskAssignments
    { task-id: uint, node-id: uint }
    {
        assignment-time: uint,
        start-time: (optional uint),
        end-time: (optional uint),
        resource-allocation: uint, ;; percentage of node capacity
        actual-cost: (optional uint)
    }
)

(define-map NetworkTopology
    { region: (string-ascii 64) }
    {
        node-count: uint,
        total-capacity: uint,
        average-latency: uint,
        utilization-rate: uint, ;; percentage
        active-tasks: uint
    }
)

(define-map SLATemplates
    { template-id: uint }
    {
        name: (string-ascii 128),
        max-latency: uint,
        min-uptime: uint, ;; percentage
        min-success-rate: uint, ;; percentage
        penalty-rate: uint, ;; ustx per violation
        reward-multiplier: uint ;; percentage bonus for exceeding SLA
    }
)

(define-map QualityOfService
    { node-id: uint, task-type: (string-ascii 128) }
    {
        priority-weight: uint,
        performance-bonus: uint,
        specialized-rate: uint
    }
)

;; Public Functions

;; Register new edge computing node
(define-public (register-edge-node
    (location (string-ascii 128))
    (node-type (string-ascii 64))
    (cpu-cores uint)
    (memory-gb uint)
    (storage-gb uint)
    (network-speed uint)
    (compute-capacity uint)
    (hourly-rate uint)
  )
  (let (
    (node-id (var-get next-node-id))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
  )
    (asserts! (> (len location) u0) err-invalid-input)
    (asserts! (> cpu-cores u0) err-invalid-input)
    (asserts! (> memory-gb u0) err-invalid-input)
    (asserts! (> compute-capacity u0) err-invalid-input)
    (asserts! (> hourly-rate u0) err-invalid-input)
    
    (map-set EdgeNodes
      { node-id: node-id }
      {
        operator: tx-sender,
        location: location,
        node-type: node-type,
        cpu-cores: cpu-cores,
        memory-gb: memory-gb,
        storage-gb: storage-gb,
        network-speed: network-speed,
        compute-capacity: compute-capacity,
        available-capacity: compute-capacity,
        status: "active",
        uptime-percentage: u100,
        reputation-score: u75, ;; Starting reputation
        hourly-rate: hourly-rate,
        total-tasks-completed: u0,
        last-heartbeat: current-time,
        created-at: current-time
      }
    )
    
    ;; Initialize performance metrics
    (map-set NodePerformanceMetrics
      { node-id: node-id }
      {
        average-latency: u0,
        success-rate: u100,
        error-count: u0,
        total-compute-hours: u0,
        revenue-earned: u0,
        last-performance-update: current-time,
        sla-compliance: u100
      }
    )
    
    (var-set next-node-id (+ node-id u1))
    (ok node-id)
  )
)

;; Submit new computing task
(define-public (submit-task
    (task-type (string-ascii 128))
    (requirements (string-ascii 512))
    (priority uint)
    (max-latency uint)
    (estimated-duration uint)
    (compute-requirements uint)
    (memory-requirements uint)
    (budget uint)
  )
  (let (
    (task-id (var-get next-task-id))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
  )
    (asserts! (> (len task-type) u0) err-invalid-input)
    (asserts! (and (>= priority u1) (<= priority u5)) err-invalid-input)
    (asserts! (> max-latency u0) err-invalid-input)
    (asserts! (> estimated-duration u0) err-invalid-input)
    (asserts! (> compute-requirements u0) err-invalid-input)
    (asserts! (> budget u0) err-invalid-input)
    
    ;; Transfer budget to contract
    (try! (stx-transfer? budget tx-sender (as-contract tx-sender)))
    
    (map-set Tasks
      { task-id: task-id }
      {
        requester: tx-sender,
        task-type: task-type,
        requirements: requirements,
        priority: priority,
        max-latency: max-latency,
        estimated-duration: estimated-duration,
        compute-requirements: compute-requirements,
        memory-requirements: memory-requirements,
        budget: budget,
        status: "pending",
        assigned-node: none,
        actual-latency: none,
        completion-time: none,
        created-at: current-time
      }
    )
    
    (var-set next-task-id (+ task-id u1))
    (ok task-id)
  )
)

;; Assign task to optimal edge node
(define-public (assign-task-to-node (task-id uint) (node-id uint))
  (let (
    (task (unwrap! (map-get? Tasks { task-id: task-id }) err-not-found))
    (node (unwrap! (map-get? EdgeNodes { node-id: node-id }) err-not-found))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
  )
    (asserts! (is-eq (get status task) "pending") err-invalid-input)
    (asserts! (is-eq (get status node) "active") err-node-offline)
    (asserts! (>= (get available-capacity node) (get compute-requirements task)) err-capacity-exceeded)
    (asserts! (>= (get memory-gb node) (get memory-requirements task)) err-capacity-exceeded)
    
    ;; Update task status
    (map-set Tasks
      { task-id: task-id }
      (merge task {
        status: "assigned",
        assigned-node: (some node-id)
      })
    )
    
    ;; Update node available capacity
    (map-set EdgeNodes
      { node-id: node-id }
      (merge node {
        available-capacity: (- (get available-capacity node) (get compute-requirements task))
      })
    )
    
    ;; Create task assignment record
    (map-set TaskAssignments
      { task-id: task-id, node-id: node-id }
      {
        assignment-time: current-time,
        start-time: none,
        end-time: none,
        resource-allocation: (/ (* (get compute-requirements task) u100) (get compute-capacity node)),
        actual-cost: none
      }
    )
    
    (ok true)
  )
)

;; Complete task and process payment
(define-public (complete-task
    (task-id uint)
    (actual-latency uint)
    (success bool)
  )
  (let (
    (task (unwrap! (map-get? Tasks { task-id: task-id }) err-not-found))
    (node-id (unwrap! (get assigned-node task) err-not-found))
    (node (unwrap! (map-get? EdgeNodes { node-id: node-id }) err-not-found))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
    (duration (- current-time (get created-at task)))
    (base-cost (/ (* (get hourly-rate node) duration) u3600)) ;; Convert to per-second rate
    (platform-cut (/ (* base-cost (var-get platform-fee)) u10000))
    (node-payment (- base-cost platform-cut))
  )
    (asserts! (is-eq (get operator node) tx-sender) err-unauthorized)
    (asserts! (is-eq (get status task) "assigned") err-invalid-input)
    
    ;; Update task completion
    (map-set Tasks
      { task-id: task-id }
      (merge task {
        status: (if success "completed" "failed"),
        actual-latency: (some actual-latency),
        completion-time: (some current-time)
      })
    )
    
    ;; Update task assignment
    (map-set TaskAssignments
      { task-id: task-id, node-id: node-id }
      (merge (unwrap! (map-get? TaskAssignments { task-id: task-id, node-id: node-id }) err-not-found) {
        end-time: (some current-time),
        actual-cost: (some base-cost)
      })
    )
    
    ;; Process payment if successful
    (if success
      (begin
        (try! (stx-transfer? node-payment (as-contract tx-sender) (get operator node)))
        
        ;; Update node metrics
        (let (
          (metrics (unwrap! (map-get? NodePerformanceMetrics { node-id: node-id }) err-not-found))
          (new-tasks-completed (+ (get total-tasks-completed node) u1))
        )
          (map-set EdgeNodes
            { node-id: node-id }
            (merge node {
              total-tasks-completed: new-tasks-completed,
              available-capacity: (+ (get available-capacity node) (get compute-requirements task))
            })
          )
          
          (map-set NodePerformanceMetrics
            { node-id: node-id }
            (merge metrics {
              revenue-earned: (+ (get revenue-earned metrics) node-payment),
              last-performance-update: current-time
            })
          )
        )
        
        ;; Refund unused budget to requester
        (if (> (get budget task) base-cost)
          (try! (stx-transfer? (- (get budget task) base-cost) (as-contract tx-sender) (get requester task)))
          true
        )
      )
      ;; Task failed - refund full budget
      (try! (stx-transfer? (get budget task) (as-contract tx-sender) (get requester task)))
    )
    
    (ok true)
  )
)

;; Update node heartbeat and status
(define-public (update-node-heartbeat (node-id uint))
  (let (
    (node (unwrap! (map-get? EdgeNodes { node-id: node-id }) err-not-found))
    (current-time (unwrap! (get-block-info? time u0) err-invalid-input))
  )
    (asserts! (is-eq (get operator node) tx-sender) err-unauthorized)
    
    (map-set EdgeNodes
      { node-id: node-id }
      (merge node {
        last-heartbeat: current-time,
        status: "active"
      })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get edge node details
(define-read-only (get-edge-node (node-id uint))
  (map-get? EdgeNodes { node-id: node-id })
)

;; Get task details
(define-read-only (get-task (task-id uint))
  (map-get? Tasks { task-id: task-id })
)

;; Get node performance metrics
(define-read-only (get-node-performance (node-id uint))
  (map-get? NodePerformanceMetrics { node-id: node-id })
)

;; Find optimal nodes for task
(define-read-only (find-optimal-nodes
    (compute-requirements uint)
    (memory-requirements uint)
    (max-latency uint)
  )
  {
    message: "Optimal node selection algorithm - implement off-chain matching",
    requirements: {
      compute: compute-requirements,
      memory: memory-requirements,
      latency: max-latency
    }
  }
)

;; Calculate network utilization
(define-read-only (get-network-utilization)
  {
    total-nodes: (- (var-get next-node-id) u1),
    total-tasks: (- (var-get next-task-id) u1),
    total-workloads: (- (var-get next-workload-id) u1),
    platform-fee: (var-get platform-fee),
    min-latency-threshold: (var-get min-latency-threshold)
  }
)

;; Get task assignment details
(define-read-only (get-task-assignment (task-id uint) (node-id uint))
  (map-get? TaskAssignments { task-id: task-id, node-id: node-id })
)

;; Admin functions

;; Update platform fee
(define-public (update-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-input) ;; Max 10%
    (var-set platform-fee new-fee)
    (ok true)
  )
)

;; Set minimum latency threshold
(define-public (set-latency-threshold (threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> threshold u0) err-invalid-input)
    (var-set min-latency-threshold threshold)
    (ok true)
  )
)

