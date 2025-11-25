# MilestoneJourney - Progressive Achievement Protocol

A Clarity smart contract for the Stacks blockchain that transforms savings into an achievement-oriented journey, where users progress toward financial destinations through consistent strides and milestone celebrations.

## Overview

MilestoneJourney reimagines wealth accumulation as a purposeful journey. Users begin their path with a clear destination, take regular strides forward, track their progress, and receive achievement bonuses along the way. The protocol encourages commitment by applying a modest cost to detours (withdrawals).

## Core Concept

Your savings journey includes:
- **Journey**: Your personal savings quest with a clear destination
- **Strides**: Forward progress through STX deposits
- **Progress**: Total distance covered toward your goal
- **Destination**: Your target savings amount
- **Detour**: Stepping back by withdrawing funds (with cost)
- **Achievement Bonus**: Rewards from the journey guide for reaching milestones
- **Detour Cost**: 1% fee for taking steps backward

## Key Features

- **Personal Journeys**: One active journey per traveler with custom titles and destinations
- **Progress Tracking**: Real-time completion rates and distance remaining
- **Journey Logbook**: Complete history of strides, detours, and achievements
- **Achievement Bonuses**: Journey guide rewards consistent progress
- **Flexible Destinations**: Update your target amount as goals evolve
- **Journey Control**: Pause/resume to prevent accidental strides
- **Auto-Reinvestment**: Optional automatic compounding of achievement bonuses

## Core Functions

### Traveler Functions

#### `begin-journey`
Start your wealth accumulation journey.

**Parameters:**
- `journey-title`: Name for your journey (up to 50 characters)
- `destination-value`: Target amount in microSTX
- `stride-size`: Planned regular deposit amount
- `stride-interval-blocks`: Blocks between planned strides
- `reinvest-achievements`: Auto-compound bonuses (true/false)

**Example:**
```clarity
(contract-call? .milestone-journey begin-journey 
  "Home Down Payment" 
  u10000000000  ;; 10,000 STX destination
  u100000000    ;; 100 STX strides
  u1008         ;; ~weekly
  true)
```

#### `take-stride`
Move forward by depositing STX.

**Parameters:**
- `stride-amount`: Amount to deposit (in microSTX)

#### `take-detour`
Withdraw funds with detour cost applied.

**Parameters:**
- `detour-amount`: Amount to withdraw (in microSTX)

**Returns:** Net amount after deducting detour cost

#### `update-destination`
Adjust your journey's target amount.

**Parameters:**
- `new-destination`: Updated destination value (in microSTX)

#### `toggle-journey-state`
Pause or resume your journey (prevents/allows strides).

### Read-Only Functions

- `get-journey-status`: View complete journey details
- `get-traveler-records`: Check lifetime forward/backward steps and achievements
- `calculate-journey-completion`: Get completion rate and distance remaining
- `get-logbook-entry`: Access specific logbook entry
- `get-log-entries`: Count total logbook entries
- `get-detour-cost`: View current detour cost rate
- `get-current-height`: Get current blockchain height

### Journey Guide Functions

#### `grant-achievement-bonus`
Award bonus progress for reaching milestones.

**Parameters:**
- `recipient`: Traveler receiving the bonus
- `bonus-amount`: Achievement bonus (in microSTX)

**Access:** Journey guide only

#### `adjust-detour-cost`
Modify the detour cost rate.

**Parameters:**
- `new-cost`: Cost in basis points (max 1000 = 10%)

**Access:** Journey guide only

## Data Structures

### Active Journey
```clarity
{
  journey-title: string-ascii 50,
  destination-value: uint,
  progress-accumulated: uint,
  stride-size: uint,
  stride-interval-blocks: uint,
  last-stride-block: uint,
  journey-started-block: uint,
  journey-enabled: bool,
  reinvest-achievements: bool
}
```

### Traveler Records
```clarity
{
  total-steps-forward: uint,
  total-steps-back: uint,
  achievement-points: uint
}
```

### Logbook Entry
```clarity
{
  entry-amount: uint,
  block-logged: uint,
  entry-category: string-ascii 20  // "stride", "checkpoint", "achievement"
}
```

## Error Codes

- `u100`: Journey guide operation only
- `u101`: No journey found for this traveler
- `u102`: Journey already active for this traveler
- `u103`: Insufficient progress for detour amount
- `u104`: Invalid input parameter
- `u105`: Journey is paused
- `u106`: Unauthorized action

## Usage Example

```clarity
;; Begin your journey
(contract-call? .milestone-journey begin-journey 
  "Emergency Fund" 
  u3000000000 u150000000 u1008 true)

;; Take your first stride
(contract-call? .milestone-journey take-stride u500000000)

;; Check progress
(contract-call? .milestone-journey calculate-journey-completion tx-sender)
;; => { completion-rate: u1666, distance-remaining: u2500000000 }

;; Take a detour if needed (1% cost applies)
(contract-call? .milestone-journey take-detour u100000000)
;; => Returns u99000000 (after 1% detour cost)
```

## Journey Philosophy

MilestoneJourney promotes healthy financial habits:

- **Clear Direction**: Every journey has a defined destination
- **Consistent Progress**: Regular strides build momentum
- **Achievement Recognition**: Bonuses celebrate milestones reached
- **Thoughtful Detours**: Cost discourages frequent backward steps
- **Flexible Goals**: Destinations can adapt to life changes

## Security Features

- One active journey per address for focused progress
- Detour costs incentivize staying on course
- Guide privileges limited to bonuses and cost adjustments
- Built-in Clarity transaction safety
- Journey state control prevents unwanted deposits
- Comprehensive input validation
