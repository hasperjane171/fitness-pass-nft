
## Overview

This smart contract manages NFT-based fitness memberships where each token represents a specific membership level with associated benefits. The system handles membership minting, tier upgrades, class scheduling, check-ins, and facility access control.

## Core Features

### Membership Management
- Mint NFT membership passes with different tiers (Basic, Premium, Elite)
- Each pass contains metadata including member details and tier level
- Transfer memberships between wallets
- Burn/revoke memberships when needed

### Access Control
- Verify membership validity before gym entry
- Check-in tracking for facility usage
- Class booking system with capacity limits
- Tier-based access restrictions to premium facilities

### Membership Tiers
- **Basic**: Access to gym equipment during standard hours
- **Premium**: Includes group fitness classes and extended hours
- **Elite**: All access plus personal training sessions and exclusive areas

### Administrative Functions
- Owner can mint new memberships
- Update membership tier levels
- Create and manage fitness classes
- Set facility capacity limits
- Pause/unpause contract operations

## Contract Structure

The contract maintains several data stores:
- NFT ownership registry
- Membership metadata (tier, expiry, status)
- Class schedules and bookings
- Check-in history
- Facility access logs

## Usage

Members use their NFT pass to:
1. Check in at gym facilities
2. Book spots in fitness classes
3. Access tier-restricted areas
4. Track their usage history

Administrators can:
1. Issue new memberships
2. Upgrade/downgrade member tiers
3. Schedule new classes
4. Monitor facility capacity
5. View access analytics

## Technical Details

Built with Clarity smart contract language for the Stacks blockchain, ensuring secure and transparent membership management without intermediaries.
