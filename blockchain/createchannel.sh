#!/bin/bash
ROOTDIR=$(cd "$(dirname "$0")" && pwd)
export PATH=${ROOTDIR}/bin:${PWD}/bin:$PATH
export FABRIC_CFG_PATH=${PWD}/configtx
export VERBOSE=false

# scripts/ 目录为 fabric-samples 原样拷贝，运行时与脚本同目录；shellcheck 默认不跟随 source，SC1091 属误报
# shellcheck disable=SC1091
. scripts/utils.sh
infoln "Creating channel carchannel."

if ! $CONTAINER_CLI info > /dev/null 2>&1 ; then
    # fatalln 在上方 source 的 utils.sh 中定义，shellcheck -x 解析不了 sourced 函数的定义顺序，属误报
    # shellcheck disable=SC2218
    fatalln "$CONTAINER_CLI network is required to be running to create a channel"
fi

# shellcheck disable=SC1091
. scripts/envVar.sh

CHANNEL_NAME=carchannel
DELAY=3
MAX_RETRY=5
VERBOSE=false
CONTAINER_CLI=docker
CONTAINER_CLI_COMPOSE=docker-compose
infoln "Using ${CONTAINER_CLI} and ${CONTAINER_CLI_COMPOSE}"

if [ ! -d "channel-artifacts" ]; then
	mkdir channel-artifacts
fi

createChannelGenesisBlock() {
    setGlobals component_supplier cartire
    which configtxgen
    # 纯风格项：沿用 fabric-samples 上游 "$?" 判断写法，行为无差异
    # shellcheck disable=SC2181
    if [ "$?" -ne 0 ]; then
        fatalln "configtxgen tool not found."
    fi
    set -x
    configtxgen -profile ChannelUsingRaft -outputBlock ./channel-artifacts/${CHANNEL_NAME}.block -channelID $CHANNEL_NAME
    res=$?
    { set +x; } 2>/dev/null
    verifyResult $res "Failed to generate channel configuration transaction..."
}

createChannel() {
	# Poll in case the raft leader is not set yet
	local rc=1
	local COUNTER=1
	infoln "Adding orderers"
	while [ "$rc" -ne 0 ] && [ "$COUNTER" -lt "$MAX_RETRY" ] ; do
		sleep $DELAY
		set -x
        # scripts/orderer.sh 为 fabric-samples 第三方脚本，运行时存在，SC1091 属误报
        # shellcheck disable=SC1091
        . scripts/orderer.sh ${CHANNEL_NAME}> /dev/null 2>&1
		res=$?
		{ set +x; } 2>/dev/null
		# 纯风格项：沿用 fabric-samples 上游写法
		# shellcheck disable=SC2219
		let rc=$res
		# 纯风格项：沿用上游 expr 写法；COUNTER 为纯数字，分词无风险
		# shellcheck disable=SC2003,SC2086
		COUNTER=$(expr $COUNTER + 1)
	done
	cat log.txt
	verifyResult $res "Channel creation failed"
}

joinChannel() {
    ORG=$1
    NODE=$2
    FABRIC_CFG_PATH=$PWD/config/
    setGlobals "$ORG" "$NODE"
    local rc=1
    local COUNTER=1
    ## Sometimes Join takes time, hence retry
    while [ "$rc" -ne 0 ] && [ "$COUNTER" -lt "$MAX_RETRY" ] ; do
        sleep $DELAY
        set -x
        peer channel join -b $BLOCKFILE >&log.txt
        res=$?
        { set +x; } 2>/dev/null
        # 纯风格项：沿用 fabric-samples 上游写法
        # shellcheck disable=SC2219
        let rc=$res
        # 纯风格项：沿用上游 expr 写法；COUNTER 为纯数字，分词无风险
        # shellcheck disable=SC2003,SC2086
        COUNTER=$(expr $COUNTER + 1)
    done
    cat log.txt
    verifyResult $res "After $MAX_RETRY attempts, peer0.org${ORG} has failed to join channel '$CHANNEL_NAME' "
}

setAnchorPeer() {
    ORG=$1
    NODE=$2
    # 同上：scripts/setAnchorPeer.sh 为 fabric-samples 第三方脚本，运行时存在
    # shellcheck disable=SC1091
    . scripts/setAnchorPeer.sh "$ORG" "$NODE" "$CHANNEL_NAME"
}

## Create channel genesis block
FABRIC_CFG_PATH=${PWD}/config/
BLOCKFILE="./channel-artifacts/${CHANNEL_NAME}.block"

infoln "Generating channel genesis block '${CHANNEL_NAME}.block'"
FABRIC_CFG_PATH=${PWD}/configtx
createChannelGenesisBlock

## Create channel
infoln "Creating channel ${CHANNEL_NAME}"
createChannel
successln "Channel '$CHANNEL_NAME' created"

## Join all the peers to the channel
infoln "Joining component_supplier peers to the channel..."
joinChannel component_supplier cartire
joinChannel component_supplier carbody
joinChannel component_supplier carinterior
infoln "Joining manufacturer peers to the channel..."
joinChannel manufacturer factory1
joinChannel manufacturer factory2
infoln "Joining store peers to the channel..."
joinChannel store sailer1
joinChannel store sailer2
infoln "Joining insurer peers to the channel..."
joinChannel insurer pcompany
joinChannel insurer rcompany
infoln "Joining maintenancer peers to the channel..."
joinChannel maintenancer fixer1
joinChannel maintenancer fixer2
infoln "Joining consumer peers to the channel..."
joinChannel consumer user1

## Set the anchor peers for each org in the channel
infoln "Setting anchor peer for component_supplier..."
setAnchorPeer component_supplier cartire
infoln "Setting anchor peer for manufacturer..."
setAnchorPeer manufacturer factory1
infoln "Setting anchor peer for store..."
setAnchorPeer store sailer1
infoln "Setting anchor peer for insurer..."
setAnchorPeer insurer pcompany
infoln "Setting anchor peer for maintenancer..."
setAnchorPeer maintenancer fixer1
infoln "Setting anchor peer for consumer..."
setAnchorPeer consumer user1

successln "Channel '$CHANNEL_NAME' joined"