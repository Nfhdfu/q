-- SF BOT
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
local ScreenGui = Instance.new("ScreenGui")
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Global
pcall(function() ScreenGui.Parent = game:GetService("CoreGui") end)
if not ScreenGui.Parent then ScreenGui.Parent = player.PlayerGui end
ScreenGui.Name = "SFBotGui"
local sfEnabled=false; local sfTeamCheck=true; local sfFriendCheck=false
local sfAutoLunge=true; local sfAutoEquip=true; local sfBotMode=0
local SF_TOOL_HB=5; local SF_SAFE=11; local SF_SWING_CD=0.001; local SF_LUNGE_CD=0.001
local sfBotConn=nil
local sfAttackTimer=0; local sfNextAttack=math.random(10,50)*0.1
local sfIsAttacking=false; local sfAttackPhase=0; local sfAttackDur=0
local sfJumpTimer=0; local sfNextJump=math.random(4,18)*0.1
local sfLastLunge=0; local sfLastSwing=0; local sfAttackDir=1
local sfNoiseOff=math.random()*100; local sfLastHealth=100; local sfHitWindow=0
local sfAdaptCaution=0; local sfAdaptAggro=0
local sfOffsideTimer=0; local sfOffsideActive=false
local sfSmoothTarget=nil; local sfLastJumpTime=0; local sfIsShaking=false
local sfPriorityTargets={}; local sfWhitelistNames={}
local sfStrafeDir=1
local sfBaitTimer=0; local sfBaitActive=false; local sfBaitDur=0
local sfHitAndRunTimer=0; local sfHitAndRun=false
local sfStrafePhase=0; local sfStrafePhaseTimer=0
local sfEnemyPattern=0
local sfFishTimer=0
local sfBaitPhase=0
local sfBaitPhaseTimer=0
local sfLastAttackSuccess=0
local sfConsecutiveHits=0
local sfEnemyApproachTimer=0
local sfPosHistory={}
local sfStuckTimer=0
local sfPatternTimer=0; local sfEnemyAttackCount=0
local sfLastEnemyDist=0; local sfEnemyDistHistory={}
local sfEnemySwingDetect=0
local sfLastRHandPos=nil; local sfRHandVel=0
local sfLastTRootPos=nil; local sfTVelSmooth=Vector3.new(0,0,0)
local function sfGetChar()
    local ch=player.Character; if not ch then return nil,nil,nil end
    local root=ch:FindFirstChild("HumanoidRootPart")
    local hum=ch:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health<=0 then return nil,nil,nil end
    return ch,root,hum
end
local function sfIsEnemy(p)
    if p==player then return false end
    local nl=p.Name:lower()
    for _,w in ipairs(sfWhitelistNames) do if nl==w:lower() then return false end end
    if sfTeamCheck and player.Team~=nil and p.Team==player.Team then return false end
    if sfFriendCheck then
        local ok,r=pcall(function() return player:IsFriendsWith(p.UserId) end)
        if ok and r then return false end
    end
    return true
end
local function sfGetNearest()
    local _,myRoot=sfGetChar(); if not myRoot then return nil end
    local nearest,nearDist=nil,math.huge
    local priNearest,priDist=nil,math.huge
    for _,p in ipairs(Players:GetPlayers()) do
        if sfIsEnemy(p) then
            local c=p.Character
            local r=c and c:FindFirstChild("HumanoidRootPart")
            local h=c and c:FindFirstChildOfClass("Humanoid")
            if r and h and h.Health>0 then
                local d=(r.Position-myRoot.Position).Magnitude
                local isPri=false
                for _,pt in ipairs(sfPriorityTargets) do
                    if p.Name:lower()==pt:lower() then isPri=true; break end
                end
                if isPri then
                    if d<priDist then priDist=d; priNearest=p end
                else
                    if d<nearDist then nearDist=d; nearest=p end
                end
            end
        end
    end
    return priNearest or nearest
end
local function sfGetAimPos(tChar)
    local rh=tChar:FindFirstChild("RightHand") or tChar:FindFirstChild("Right Arm")
    local torso=tChar:FindFirstChild("UpperTorso") or tChar:FindFirstChild("Torso") or tChar:FindFirstChild("HumanoidRootPart")
    local head=tChar:FindFirstChild("Head")
    local cycle=math.floor(tick()/0.04)%5
    if cycle==0 then return rh and rh.Position or (torso and torso.Position)
    elseif cycle==1 then return torso and torso.Position or (rh and rh.Position)
    elseif cycle==2 then return head and head.Position or (torso and torso.Position)
    elseif cycle==3 then return torso and torso.Position or (rh and rh.Position)
    else return rh and rh.Position or (torso and torso.Position)
    end
end
local function sfDoAim(root2,aimPos)
    local myChar2=player.Character
    local rh=myChar2 and (myChar2:FindFirstChild("RightHand") or myChar2:FindFirstChild("Right Arm"))
    local originPos
    if rh then
        originPos=Vector3.new(rh.Position.X, root2.Position.Y, rh.Position.Z)
    else
        originPos=root2.Position
    end
    local targetFlat=Vector3.new(aimPos.X, root2.Position.Y, aimPos.Z)
    local dir=targetFlat-originPos
    if dir.Magnitude<0.1 then return end
    local fwd=dir.Unit
    if rh then
        local rhOff=Vector3.new(rh.Position.X-root2.Position.X, 0, rh.Position.Z-root2.Position.Z)
        local rightAxis=Vector3.new(fwd.Z,0,-fwd.X)
        local lateral=rhOff:Dot(rightAxis)
        local distToTarget=dir.Magnitude
        if distToTarget>0.3 then
            local angle=math.atan(lateral/distToTarget)
            root2.CFrame=CFrame.new(root2.Position,root2.Position+fwd)*CFrame.Angles(0,-angle,0)
            return
        end
    end
    root2.CFrame=CFrame.new(root2.Position,root2.Position+fwd)
end
local function sfDoJump(hum2,dist2)
    local now=tick(); if now-sfLastJumpTime<0.7 then return end
    local ch=player.Character
    local hum=ch and ch:FindFirstChildOfClass("Humanoid")
    local st=hum and hum:GetState()
    if st==Enum.HumanoidStateType.Freefall then return end
    if st==Enum.HumanoidStateType.Jumping then return end
    sfLastJumpTime=now
    pcall(function() hum2:ChangeState(Enum.HumanoidStateType.Jumping) end)
end
local function sfMoveAir(hum2,root2,targetPos)
    local myPos=root2.Position
    local flat=Vector3.new(targetPos.X,myPos.Y,targetPos.Z)
    hum2:MoveTo(flat)
end
local function sfDoShake(root2,angleDeg,times,interval)
    task.spawn(function()
        sfIsShaking=true
        for i=1,times do
            if not root2 or not root2.Parent then break end
            local d2=(i%2==0) and angleDeg or -angleDeg
            pcall(function() root2.CFrame=root2.CFrame*CFrame.Angles(0,math.rad(d2),0) end)
            task.wait(interval)
        end
        sfIsShaking=false
    end)
end
local function sfHasFloor(pos)
    local ray=RaycastParams.new()
    ray.FilterDescendantsInstances={player.Character}
    ray.FilterType=Enum.RaycastFilterType.Exclude
    local result=workspace:Raycast(pos+Vector3.new(0,0.5,0),Vector3.new(0,-6,0),ray)
    return result~=nil
end
local function sfCheckWall(fromPos,toPos)
    local dir=(toPos-fromPos)
    local flat=Vector3.new(dir.X,0,dir.Z)
    if flat.Magnitude<0.1 then return false end
    local ray=RaycastParams.new()
    ray.FilterDescendantsInstances={player.Character}
    ray.FilterType=Enum.RaycastFilterType.Exclude
    local result=workspace:Raycast(fromPos+Vector3.new(0,0.5,0),flat.Unit*math.min(flat.Magnitude,8),ray)
    return result~=nil
end
local function sfWallAvoid(fromPos,root2)
    local right=Vector3.new(root2.CFrame.RightVector.X,0,root2.CFrame.RightVector.Z)
    local left=-right
    local ray=RaycastParams.new()
    ray.FilterDescendantsInstances={player.Character}
    ray.FilterType=Enum.RaycastFilterType.Exclude
    local rRes=workspace:Raycast(fromPos+Vector3.new(0,0.5,0),right*5,ray)
    local lRes=workspace:Raycast(fromPos+Vector3.new(0,0.5,0),left*5,ray)
    if not rRes then return right end
    if not lRes then return left end
    return right
end
local function sfSmoothMove(hum2,root2,targetPos)
    local myPos=root2.Position
    local flat=Vector3.new(targetPos.X,myPos.Y,targetPos.Z)
    local ch=player.Character
    local hum=ch and ch:FindFirstChildOfClass("Humanoid")
    local st=hum and hum:GetState()
    local airborne=st==Enum.HumanoidStateType.Freefall or st==Enum.HumanoidStateType.Jumping
    if airborne then
        hum2:MoveTo(flat)
        return
    end
    if not sfHasFloor(flat) then
        local safeDir=(myPos-flat)
        if safeDir.Magnitude>0.1 then
            local safePos=myPos+safeDir.Unit*2
            if sfHasFloor(safePos) then
                hum2:MoveTo(safePos)
                sfSmoothTarget=safePos
                return
            end
        end
        return
    end
    if sfSmoothTarget then
        local d=(sfSmoothTarget-flat).Magnitude
        if d<0.1 then
            sfStuckTimer=sfStuckTimer+0.016
            if sfStuckTimer>0.4 then
                sfSmoothTarget=nil; sfStuckTimer=0
            end
        else
            sfStuckTimer=0
        end
        flat=sfSmoothTarget:Lerp(flat,0.45)
    end
    sfSmoothTarget=flat
    hum2:MoveTo(flat)
end
local function sfStopBot()
    sfEnabled=false
    if sfBotConn then sfBotConn:Disconnect(); sfBotConn=nil end
end
local function sfStartBot()
    local ch,_r,_h=sfGetChar(); if not ch then return end
    sfStrafeDir=1; sfAttackTimer=0; sfJumpTimer=0
    sfNextAttack=math.random(4,14)*0.1; sfNextJump=math.random(6,16)*0.1
    sfIsAttacking=false; sfSmoothTarget=nil
    sfLastHealth=100; sfHitWindow=0; sfAdaptCaution=0; sfAdaptAggro=0
    sfLastTRootPos=nil; sfTVelSmooth=Vector3.new(0,0,0)
    local cw=0; local dodgeCt=0
    local bType=0; local bDur=0; local bCd=0; local bTimer=0
    local oDir=1; local oFlipCd=math.random(28,65)*0.1; local oFlipT=0
    local spinOn=false; local spinT=0; local spinA=0
    local missStreak=0; local hitStreak=0; local swingCt=0
    local fakePause=false; local fakeTimer=0
    local comboCount=0; local lastHitTime=0
    local pressureTimer=0; local pressureActive=false
    local eSwingLast3={0,0,0}; local eSwingIdx=0
    local eSwingAvgInterval=0.6; local lastESwingTime=0
    local anticipateDir=0; local anticipateTimer=0
    local dashCd=0; local dashActive=false; local dashTimer=0; local dashVec=Vector3.new()
    local revengeMode=false; local revengeTimer=0; local lastDmgTime=0
    local stallActive=false; local stallTimer=0; local stallDir=0
    local jcActive=false; local jcTimer=0
    local crossupActive=false; local crossupTimer=0; local crossupPhase=0
    local doubleFake=false; local dfTimer=0; local dfPhase=0
    local swingPredReady=false; local swingPredTimer=0
    local orbitRev=false; local orbitRevTimer=0
    local stepbackActive=false; local stepbackTimer=0
    local lungeFloatActive=false; local lungeFloatTimer=0
    local aboveEnemy=false; local heightCheckT=0
    local partMaxActive=false; local partMaxTimer=0; local partMaxVec=Vector3.new()
    local firstHitMode=true; local firstHitTimer=0
    local edgePushActive=false; local edgePushTimer=0
    local tickPerfectCd=0; local tickPerfectReady=false
    local dirChangePending=false; local dirChangeVec=Vector3.new()
    local aggression=0.5
    local recoveryPunishReady=false; local recoveryPunishTimer=0
    local eLungeLastTime=0; local eLungeLandTimer=0; local eLungeLanding=false
    local tipRangeMin=5.5; local tipRangeMax=8.5
    local momentumCancelActive=false; local momentumCancelTimer=0
    local sprintLungeActive=false; local sprintLungeTimer=0
    local overheadBaitActive=false; local overheadBaitTimer=0
    local eOverhead=false; local eOverheadTimer=0
    local turnAroundActive=false; local turnAroundTimer=0
    local spacingScore=0
    local lastELungeEndTime=0
    sfBotConn=RunService.Heartbeat:Connect(function(dt)
        if not sfEnabled then sfStopBot(); return end
        pcall(function()
            local ch2,root2,hum2=sfGetChar(); if not ch2 then return end
            sfAttackTimer=sfAttackTimer+dt; sfJumpTimer=sfJumpTimer+dt
            sfHitWindow=sfHitWindow+dt; bTimer=bTimer+dt
            bCd=math.max(bCd-dt,0); cw=math.max(cw-dt,0); oFlipT=oFlipT+dt
            dashCd=math.max(dashCd-dt,0); anticipateTimer=math.max(anticipateTimer-dt,0)
            swingPredTimer=math.max(swingPredTimer-dt,0); tickPerfectCd=math.max(tickPerfectCd-dt,0)
            recoveryPunishTimer=math.max(recoveryPunishTimer-dt,0)
            if eLungeLanding then eLungeLandTimer=eLungeLandTimer+dt end
            if revengeMode then revengeTimer=revengeTimer-dt; if revengeTimer<=0 then revengeMode=false end end
            if fakePause then fakeTimer=fakeTimer-dt; if fakeTimer<=0 then fakePause=false end end
            if orbitRev then orbitRevTimer=orbitRevTimer-dt; if orbitRevTimer<=0 then orbitRev=false end end
            if firstHitMode then firstHitTimer=firstHitTimer+dt; if firstHitTimer>7 then firstHitMode=false end end
            if eOverhead then eOverheadTimer=eOverheadTimer+dt; if eOverheadTimer>0.5 then eOverhead=false; eOverheadTimer=0 end end
            local enemy=sfGetNearest()
            if not enemy then hum2:MoveTo(root2.Position); return end
            local tChar=enemy.Character
            local tRoot=tChar and tChar:FindFirstChild("HumanoidRootPart")
            if not tRoot then hum2:MoveTo(root2.Position); return end
            local now=tick()
            local myPos=root2.Position
            local tPos=tRoot.Position
            local tVel=tRoot.Velocity
            local myFlat=Vector3.new(myPos.X,0,myPos.Z)
            local tFlat=Vector3.new(tPos.X,0,tPos.Z)
            local diff=myFlat-tFlat
            local dist=diff.Magnitude
            local toMeU=dist>0.1 and diff.Unit or Vector3.new(0,0,1)
            local toTU=-toMeU
            local heightDiff=myPos.Y-tPos.Y
            if sfLastTRootPos then
                sfTVelSmooth=sfTVelSmooth:Lerp((tRoot.Position-sfLastTRootPos)/math.max(dt,0.001),0.3)
            end
            sfLastTRootPos=tRoot.Position
            local fv=Vector3.new(sfTVelSmooth.X,0,sfTVelSmooth.Z)
            local espd=fv.Magnitude
            local eVelY=sfTVelSmooth.Y
            local tR=Vector3.new(tRoot.CFrame.RightVector.X,0,tRoot.CFrame.RightVector.Z)
            local tEU=dist>0.1 and (tFlat-myFlat).Unit or Vector3.new(0,0,-1)
            local tER=Vector3.new(-tEU.Z,0,tEU.X)
            local eRV=fv:Dot(tEU)
            local eLV=fv:Dot(tER)
            local myR=Vector3.new(root2.CFrame.RightVector.X,0,root2.CFrame.RightVector.Z)
            local rH=tChar:FindFirstChild("RightHand") or tChar:FindFirstChild("Right Arm")
            local rHP=rH and rH.Position or tPos
            local dRH=(myPos-rHP).Magnitude
            local pRHV=sfRHandVel
            if sfLastRHandPos then sfRHandVel=(rHP-sfLastRHandPos).Magnitude/math.max(dt,0.001) end
            sfLastRHandPos=rHP
            local t2=now+sfNoiseOff
            local noise=Vector3.new(math.sin(t2*1.3)*0.045,0,math.cos(t2*1.7)*0.045)
            local curHP=hum2.Health
            local botLow=curHP<40; local botCrit=curHP<20
            if curHP<sfLastHealth then
                local dmg=sfLastHealth-curHP
                sfAdaptCaution=math.min(sfAdaptCaution+dmg*0.012,3.0)
                sfAdaptAggro=math.max(sfAdaptAggro-dmg*0.006,-1)
                hitStreak=0; lastDmgTime=now; comboCount=0; firstHitMode=false
                revengeMode=true; revengeTimer=3.2
                aggression=math.max(aggression-0.18,0.05)
            end
            sfLastHealth=curHP
            if sfHitWindow>=5 then
                sfHitWindow=0
                sfAdaptCaution=math.max(sfAdaptCaution-0.12,0)
                sfAdaptAggro=math.min(sfAdaptAggro+0.08,1)
                aggression=math.min(aggression+0.09,1.0)
            end
            local tHum=tChar:FindFirstChildOfClass("Humanoid")
            local eHP=tHum and tHum.Health or 100
            local eLow=eHP<50; local eCrit=eHP<20
            local eMiss=pRHV>20 and sfRHandVel<9 and dist<18
            if eMiss then
                cw=0.75; missStreak=missStreak+1
                local interval=now-lastESwingTime
                if interval>0.05 then
                    eSwingIdx=(eSwingIdx%3)+1; eSwingLast3[eSwingIdx]=interval
                    local sum=0; local cnt=0
                    for _,v in ipairs(eSwingLast3) do if v>0 then sum=sum+v; cnt=cnt+1 end end
                    if cnt>0 then eSwingAvgInterval=sum/cnt end
                    lastESwingTime=now
                    swingPredTimer=eSwingAvgInterval*0.78; swingPredReady=true
                    tickPerfectCd=eSwingAvgInterval*0.88; tickPerfectReady=true
                end
            end
            local lSpd=tVel:Dot(toMeU)
            local eLunge=lSpd>10 or (sfRHandVel>24 and dist<14)
            local eSwinging=sfRHandVel>18
            local eKite=eRV<-3 and sfRHandVel>14
            local eRet=tVel:Dot(toTU)>7
            if eRV>4 then sfEnemyApproachTimer=sfEnemyApproachTimer+dt
            else sfEnemyApproachTimer=math.max(sfEnemyApproachTimer-dt*2,0) end
            local tHum2=tChar:FindFirstChildOfClass("Humanoid")
            local tState=tHum2 and tHum2:GetState()
            local eLunging=tState==Enum.HumanoidStateType.Freefall and lSpd>6 and sfRHandVel>15
            if eLunging then
                if now-eLungeLastTime>0.3 then eLungeLastTime=now end
            end
            local eLungeJustLanded=(now-eLungeLastTime)<1.2 and tState==Enum.HumanoidStateType.Running
            if eLungeJustLanded and not eLungeLanding then
                eLungeLanding=true; eLungeLandTimer=0
                lastELungeEndTime=now
            end
            if eLungeLanding and eLungeLandTimer>0.5 then eLungeLanding=false; eLungeLandTimer=0 end
            if eVelY>5 and dist<14 then
                eOverhead=true; eOverheadTimer=0
            end
            sfPatternTimer=sfPatternTimer+dt
            if sfPatternTimer>0.12 then
                sfPatternTimer=0
                table.insert(sfEnemyDistHistory,dist)
                if #sfEnemyDistHistory>14 then table.remove(sfEnemyDistHistory,1) end
                if #sfEnemyDistHistory>=7 then
                    local avg=0
                    for i=2,#sfEnemyDistHistory do avg=avg+(sfEnemyDistHistory[i]-sfEnemyDistHistory[i-1]) end
                    avg=avg/(#sfEnemyDistHistory-1)
                    if avg>1.0 then sfEnemyPattern=1
                    elseif avg<-1.0 then sfEnemyPattern=2
                    elseif espd<1.5 then sfEnemyPattern=3
                    elseif math.abs(eLV)>4.5 then sfEnemyPattern=4
                    else sfEnemyPattern=0 end
                end
            end
            if eSwinging and now-lastESwingTime>0.05 then
                anticipateDir=eLV>1 and 1 or eLV<-1 and -1 or 0
                anticipateTimer=0.20; lastESwingTime=now
            end
            pressureTimer=pressureTimer+dt
            if dist<9 and not sfIsAttacking then pressureActive=pressureTimer>0.95
            else if dist>12 then pressureTimer=0; pressureActive=false end end
            heightCheckT=heightCheckT+dt
            if heightCheckT>0.25 then heightCheckT=0; aboveEnemy=heightDiff>2.0 end
            spacingScore=dist-(tipRangeMin+tipRangeMax)*0.5
            local dS,dE,dAMin,dAMax,dLC,oSpd,rDist,swMn,swMx,isD,isR
            if sfBotMode==1 then
                isD=true; dS=13+sfAdaptCaution*0.6; dE=8; oSpd=5.5; rDist=7
                dAMin=1.8; dAMax=7.0; dLC=0.30; swMn=tipRangeMin; swMx=tipRangeMax
            elseif sfBotMode==2 then
                isR=true; dS=8+sfAdaptCaution*0.08; dE=3; oSpd=12; rDist=2
                dAMin=0.35; dAMax=2.5; dLC=0.04; swMn=tipRangeMin; swMx=tipRangeMax
            else
                if sfEnemyPattern==1 then
                    isR=true; dS=9; dE=4; oSpd=10.5; rDist=2; dAMin=0.45; dAMax=2.4; dLC=0.05
                elseif sfEnemyPattern==2 then
                    isD=true; dS=13; dE=7.5; oSpd=5.5; rDist=7; dAMin=1.4; dAMax=6.5; dLC=0.28
                elseif sfEnemyPattern==3 then
                    dS=10; dE=5; oSpd=9; rDist=4; dAMin=0.28; dAMax=1.8; dLC=0.08
                elseif sfEnemyPattern==4 then
                    dS=11; dE=5.5; oSpd=9.5; rDist=4; dAMin=0.45; dAMax=2.8; dLC=0.12
                else
                    local r=math.random(); isD=r<0.3; isR=r>0.7
                    dS=SF_SAFE+sfAdaptCaution*0.5; dE=6; oSpd=8; rDist=5
                    dAMin=0.7; dAMax=3.8; dLC=0.18
                end
                swMn=tipRangeMin; swMx=tipRangeMax
            end
            if revengeMode then dAMin=dAMin*0.58; dAMax=dAMax*0.58 end
            if botCrit then oSpd=oSpd*0.78; dS=dS+3 end
            if firstHitMode then dAMin=dAMin*0.45; dAMax=dAMax*0.45 end
            if aggression>0.7 then dAMin=dAMin*0.78; dAMax=dAMax*0.78 end
            if aboveEnemy then oSpd=oSpd*1.14 end
            local hum=ch2:FindFirstChildOfClass("Humanoid")
            local myState=hum and hum:GetState()
            local inAir=myState==Enum.HumanoidStateType.Freefall or myState==Enum.HumanoidStateType.Jumping
            if not sfIsShaking then
                local ap=sfGetAimPos(tChar)
                if ap then sfDoAim(root2,ap) end
            end
            myR=Vector3.new(root2.CFrame.RightVector.X,0,root2.CFrame.RightVector.Z)
            if oFlipT>oFlipCd then
                oFlipT=0; oFlipCd=math.random(26,68)*0.1
                if math.random()<0.22 then
                    oDir=-oDir
                    task.delay(math.random(3,9)*0.1,function() oDir=-oDir end)
                end
            end
            if sfJumpTimer>=sfNextJump then
                sfDoJump(hum2,dist); sfJumpTimer=0
                if isR then sfNextJump=dist<dS+2 and math.random(6,16)*0.1 or math.random(14,30)*0.1
                elseif isD then sfNextJump=cw>0 and math.random(2,4)*0.1 or math.random(18,42)*0.1
                else sfNextJump=math.random(10,28)*0.1 end
            end
            local finish=(eLow or eCrit) and dist<dS+5
            if eCrit then finish=true end
            if lungeFloatActive then
                lungeFloatTimer=lungeFloatTimer+dt
                local et=ch2:FindFirstChildWhichIsA("Tool")
                if et and et.Parent==ch2 then pcall(function() et:Activate();et:Deactivate() end) end
                sfSmoothMove(hum2,root2,myPos+(-tR*2.2+toTU*3.8).Unit*oSpd*1.45+noise)
                if lungeFloatTimer>=0.22 then lungeFloatActive=false; lungeFloatTimer=0 end
                return
            end
            if sprintLungeActive then
                sprintLungeTimer=sprintLungeTimer+dt
                if sprintLungeTimer<0.20 then
                    sfSmoothMove(hum2,root2,myPos+(-tR*1.5+toTU*4).Unit*oSpd*1.6+noise)
                else
                    local et=ch2:FindFirstChildWhichIsA("Tool")
                    if et and et.Parent==ch2 then pcall(function() et:Activate();et:Deactivate() end) end
                    sfSmoothMove(hum2,root2,myPos+toTU*3+noise)
                    if sprintLungeTimer>=0.38 then sprintLungeActive=false; sprintLungeTimer=0 end
                end
                return
            end
            if partMaxActive then
                partMaxTimer=partMaxTimer+dt
                sfSmoothMove(hum2,root2,myPos+partMaxVec+noise)
                local et=ch2:FindFirstChildWhichIsA("Tool")
                if et and et.Parent==ch2 then pcall(function() et:Activate();et:Deactivate() end) end
                if partMaxTimer>=0.13 then partMaxActive=false; partMaxTimer=0 end
                return
            end
            if turnAroundActive then
                turnAroundTimer=turnAroundTimer+dt
                if not sfIsShaking then
                    root2.CFrame=CFrame.new(myPos,myPos+toTU)
                end
                local et=ch2:FindFirstChildWhichIsA("Tool")
                if et and et.Parent==ch2 then pcall(function() et:Activate();et:Deactivate() end) end
                sfSmoothMove(hum2,root2,myPos+toTU*3+noise)
                if turnAroundTimer>=0.30 then turnAroundActive=false; turnAroundTimer=0 end
                return
            end
            if overheadBaitActive then
                overheadBaitTimer=overheadBaitTimer+dt
                sfSmoothMove(hum2,root2,myPos+toMeU*3.5+noise)
                if eOverhead then
                    sfDoJump(hum2,dist)
                    overheadBaitActive=false; overheadBaitTimer=0
                    lungeFloatActive=true; lungeFloatTimer=0
                    return
                end
                if overheadBaitTimer>0.45 then overheadBaitActive=false; overheadBaitTimer=0 end
                return
            end
            if dirChangePending and inAir then
                sfSmoothMove(hum2,root2,myPos+dirChangeVec+noise)
                dirChangePending=false; return
            end
            if dashActive then
                dashTimer=dashTimer+dt
                sfSmoothMove(hum2,root2,myPos+dashVec+noise)
                local et=ch2:FindFirstChildWhichIsA("Tool")
                if et and et.Parent==ch2 then pcall(function() et:Activate();et:Deactivate() end) end
                if dashTimer>=0.15 then dashActive=false; dashTimer=0 end
                return
            end
            if jcActive then
                jcTimer=jcTimer+dt
                local et=ch2:FindFirstChildWhichIsA("Tool")
                if et and et.Parent==ch2 then pcall(function() et:Activate();et:Deactivate() end) end
                sfSmoothMove(hum2,root2,myPos+(-tR*2+toTU*3).Unit*oSpd+noise)
                if jcTimer>=0.19 then jcActive=false; jcTimer=0 end
                return
            end
            if momentumCancelActive then
                momentumCancelTimer=momentumCancelTimer+dt
                hum2:MoveTo(myPos)
                if momentumCancelTimer>=0.18 then
                    momentumCancelActive=false; momentumCancelTimer=0
                    sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                    sfAttackDir=1; sfAttackDur=0.7; sfNextAttack=0
                end
                return
            end
            if stallActive then
                stallTimer=stallTimer+dt
                local sw=(stallTimer<0.10) and (tR*stallDir*2.8) or (-tR*stallDir*2.8)
                sfSmoothMove(hum2,root2,myPos+sw+noise)
                if stallTimer>=0.19 then
                    stallActive=false; stallTimer=0
                    sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                    sfAttackDir=1; sfAttackDur=0.52; sfNextAttack=0
                end
                return
            end
            if crossupActive then
                crossupTimer=crossupTimer+dt
                if crossupPhase==0 then
                    sfSmoothMove(hum2,root2,myPos+(-tR*3.2+toTU*2).Unit*5.5+noise)
                    if crossupTimer>0.16 then crossupPhase=1; crossupTimer=0 end
                else
                    sfSmoothMove(hum2,root2,myPos+(tR*3+toTU*1.5).Unit*5+noise)
                    local et=ch2:FindFirstChildWhichIsA("Tool")
                    if et and et.Parent==ch2 then pcall(function() et:Activate();et:Deactivate() end) end
                    if crossupTimer>0.18 then crossupActive=false; crossupTimer=0; crossupPhase=0 end
                end
                return
            end
            if doubleFake then
                dfTimer=dfTimer+dt
                if dfPhase==0 then
                    sfSmoothMove(hum2,root2,myPos-tR*5.5+noise)
                    if dfTimer>0.15 then dfPhase=1; dfTimer=0 end
                elseif dfPhase==1 then
                    sfSmoothMove(hum2,root2,myPos+tR*5.5+noise)
                    if dfTimer>0.13 then dfPhase=2; dfTimer=0 end
                else
                    sfSmoothMove(hum2,root2,myPos+(-tR*4+toTU*2.5).Unit*6+noise)
                    if dfTimer>0.19 then
                        doubleFake=false; dfTimer=0; dfPhase=0
                        sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                        sfAttackDir=1; sfAttackDur=0.62; sfNextAttack=0
                    end
                end
                return
            end
            if stepbackActive then
                stepbackTimer=stepbackTimer+dt
                sfSmoothMove(hum2,root2,myPos+toMeU*4.5+noise)
                if eLunge or cw>0 then
                    sfDoJump(hum2,dist)
                    if dashCd<=0 then
                        dashActive=true; dashTimer=0; dashCd=0.72
                        dashVec=(-tR*3+toTU*2).Unit*5.5
                    else
                        sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                        sfAttackDir=1; sfAttackDur=0.62; sfNextAttack=0
                    end
                    stepbackActive=false; stepbackTimer=0; cw=0; return
                end
                if stepbackTimer>0.26 then stepbackActive=false; stepbackTimer=0 end
                return
            end
            if edgePushActive then
                edgePushTimer=edgePushTimer+dt
                sfSmoothMove(hum2,root2,myPos+toTU*4+noise)
                local et=ch2:FindFirstChildWhichIsA("Tool")
                if et and et.Parent==ch2 then pcall(function() et:Activate();et:Deactivate() end) end
                if edgePushTimer>=0.42 or dist>15 then edgePushActive=false; edgePushTimer=0 end
                return
            end
            if spinOn then
                spinT=spinT+dt; spinA=spinA+dt*750
                local rad=math.rad(spinA)
                if not sfIsShaking then root2.CFrame=CFrame.new(myPos,myPos+Vector3.new(math.sin(rad),0,math.cos(rad))) end
                local et=ch2:FindFirstChildWhichIsA("Tool")
                if et and et.Parent==ch2 then pcall(function() et:Activate();et:Deactivate() end) end
                sfSmoothMove(hum2,root2,myPos+(-tR*3.5+toMeU*0.3).Unit*oSpd+noise)
                if spinT>=0.26 then spinOn=false;spinT=0;spinA=0;sfIsAttacking=false end
                return
            end
            if recoveryPunishReady and recoveryPunishTimer<=0 and not sfIsAttacking and dist<dS+4 then
                recoveryPunishReady=false
                sfDoJump(hum2,dist)
                local enterD=(-tR*2.5+toTU*2).Unit
                sfSmoothMove(hum2,root2,myPos+enterD*math.clamp(dist*0.5,3,6.5)+noise)
                sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                sfAttackDir=1; sfAttackDur=0.75; sfNextAttack=0
                hitStreak=hitStreak+1; comboCount=comboCount+1
                return
            end
            if tickPerfectReady and tickPerfectCd<=0 and not sfIsAttacking and dist<dS+4 then
                tickPerfectReady=false; sfDoJump(hum2,dist)
                sfSmoothMove(hum2,root2,myPos+(-tR*2.6+toTU*1.9).Unit*math.clamp(dist*0.5,3,7)+noise)
                sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                sfAttackDir=1; sfAttackDur=0.78; sfNextAttack=0
                hitStreak=hitStreak+1; comboCount=comboCount+1; return
            end
            if swingPredReady and swingPredTimer<=0 and not sfIsAttacking and dist<dS+3 then
                swingPredReady=false; sfDoJump(hum2,dist)
                sfSmoothMove(hum2,root2,myPos+(-tR*2.8+toTU*1.8).Unit*math.clamp(dist*0.5,3.5,7)+noise)
                sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                sfAttackDir=1; sfAttackDur=0.88; sfNextAttack=0
                hitStreak=hitStreak+1; comboCount=comboCount+1; return
            end
            if eOverhead and not turnAroundActive and not sfIsAttacking and dist<10 then
                turnAroundActive=true; turnAroundTimer=0
                sfDoJump(hum2,dist); return
            end
            if cw>0 and not sfIsAttacking then
                sfDoJump(hum2,dist)
                local boost=missStreak>=3 and 1.40 or 1.0
                local ed=math.clamp(dist*0.5,3,7)*boost
                sfSmoothMove(hum2,root2,myPos+(-tR*2.8+toTU*1.7).Unit*ed+noise)
                sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                sfAttackDir=1; sfAttackDur=0.98; sfNextAttack=0
                cw=0; hitStreak=hitStreak+1; comboCount=comboCount+1
                if comboCount>=3 and dashCd<=0 then
                    dashActive=true; dashTimer=0; dashCd=1.3
                    dashVec=(-tR*3+toTU*2).Unit*6
                end
                return
            end
            if eLunge and dist<dS+3 and (now-sfLastLunge)>dLC then
                sfLastLunge=now; sfDoJump(hum2,dist)
                eLungeLanding=true; eLungeLandTimer=0
                recoveryPunishReady=true; recoveryPunishTimer=0.55
                local lat=tVel:Dot(tR)
                local ds
                if anticipateTimer>0 then ds=anticipateDir>=0 and -tR or tR
                elseif lat>2 then ds=-tR
                elseif lat<-2 then ds=math.random()<0.75 and -tR or tR
                else dodgeCt=dodgeCt+1; ds=dodgeCt%5==0 and tR or -tR end
                local dm=botLow and dE*1.25 or dE
                sfSmoothMove(hum2,root2,myPos+(ds*4.0+toMeU*0.3).Unit*dm+noise)
                dirChangePending=true; dirChangeVec=(-tR*3.5+toTU*1.8).Unit*5
                if missStreak>=2 and math.random()<0.28 then
                    spinOn=true; spinT=0; spinA=0
                    sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                elseif not botLow and dashCd<=0 and math.random()<0.52 then
                    dashActive=true; dashTimer=0; dashCd=0.78
                    dashVec=(-tR*3.5+toTU*1.5).Unit*5.5
                elseif not botLow and math.random()<0.20 then
                    jcActive=true; jcTimer=0; sfDoJump(hum2,dist)
                else
                    sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                    sfAttackDir=1; sfAttackDur=0.58; sfNextAttack=0
                end
                return
            end
            if sfHitAndRun then
                sfHitAndRunTimer=sfHitAndRunTimer+dt; lastHitTime=now
                local runMag=botLow and 7 or (comboCount>=2 and 2.8 or 4.2)
                local runDur=botLow and 0.5 or (comboCount>=2 and 0.14 or 0.22)
                sfSmoothMove(hum2,root2,myPos+(toMeU*0.65+(-tR)*1.7).Unit*runMag+noise)
                if sfHitAndRunTimer>runDur then sfHitAndRun=false; sfHitAndRunTimer=0 end
                return
            end
            if eKite and (now-sfLastLunge)>dLC then
                sfLastLunge=now
                sfSmoothMove(hum2,root2,myPos+(-toMeU*1.0+(-tR)*2.3).Unit*7.5+noise)
                sfDoJump(hum2,dist)
                if dist<dS+2 then
                    sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                    sfAttackDir=1; sfAttackDur=0.48; sfNextAttack=0
                end
                return
            end
            if isD and sfEnemyApproachTimer>0.20 and dist<dS+2 and not sfIsAttacking and cw<=0 then
                sfSmoothMove(hum2,root2,myPos+(-tR*3.3+toMeU*0.35).Unit*5+noise)
                return
            end
            if eRet and dist>dS then
                local cd
                if sfEnemyPattern==1 then cd=(-toMeU*2.6+(-tR)*1.7).Unit
                elseif sfEnemyPattern==4 then cd=(-toMeU*1.8+(-tR)*1.3+(eLV>0 and tER or -tER)*0.4).Unit
                else cd=(-toMeU*2.2+(-tR)*1.0).Unit end
                sfSmoothMove(hum2,root2,myPos+cd*9.5+noise)
                return
            end
            if aboveEnemy and not sfIsAttacking and dist<dS+3 and dist>5 and not finish then
                sfDoJump(hum2,dist)
                sfSmoothMove(hum2,root2,myPos+(-tR*2+toTU*3).Unit*7+noise)
                if dist<dS then lungeFloatActive=true; lungeFloatTimer=0 end
                return
            end
            if pressureActive and not sfIsAttacking and not finish then
                sfDoJump(hum2,dist)
                local r=math.random()
                if dashCd<=0 and r<0.38 then
                    dashActive=true; dashTimer=0; dashCd=0.95
                    dashVec=(-tR*3+toTU*1.8).Unit*5.2
                elseif r<0.55 and not doubleFake then
                    doubleFake=true; dfTimer=0; dfPhase=0
                elseif r<0.70 then
                    momentumCancelActive=true; momentumCancelTimer=0
                else
                    sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                    sfAttackDir=1; sfAttackDur=0.52; sfNextAttack=0
                end
                pressureTimer=0; pressureActive=false; return
            end
            if fakePause and not finish then
                sfSmoothMove(hum2,root2,myPos+(toMeU*0.35+(-tR)*1.9).Unit*3+noise)
                return
            end
            local tooClose=dist<tipRangeMin-0.5 and not sfIsAttacking and not finish
            local tooFar=dist>tipRangeMax+1.5 and not sfIsAttacking and not finish
            if tooClose then
                sfSmoothMove(hum2,root2,myPos+(toMeU*1.5+(-tR)*0.5).Unit*3+noise)
                return
            end
            local hold=not finish and isD and eRV>3 and dist<dS+3 and cw<=0
            local fhit=not sfIsAttacking and dRH>=swMn and dRH<=swMx+1
            if fhit or finish or firstHitMode then hold=false end
            if not sfIsAttacking and sfAttackTimer>=sfNextAttack and not hold then
                sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0; swingCt=swingCt+1
                if firstHitMode then firstHitMode=false end
                local r=math.random()
                if r<0.68 then sfAttackDir=1
                elseif r<0.87 then sfAttackDir=-1
                else sfAttackDir=2 end
                sfAttackDur=finish and math.random(1,3)*0.1 or math.random(3,9)*0.1
                sfDoJump(hum2,dist)
                local base=dAMin+math.random()*(dAMax-dAMin)
                local trick=math.random()
                if trick<0.08 and not finish and comboCount<2 then
                    fakePause=true; fakeTimer=base*0.50; sfNextAttack=base*0.30
                elseif trick<0.15 and not finish and dist<dS+2 then
                    stallActive=true; stallTimer=0; stallDir=(math.random()<0.5 and 1 or -1)
                    sfIsAttacking=false; sfAttackTimer=0
                elseif trick<0.22 and not finish and dist<dS+1 and swingCt>3 then
                    crossupActive=true; crossupTimer=0; crossupPhase=0
                    sfIsAttacking=false; sfAttackTimer=0
                elseif trick<0.28 and not finish and dist<dS then
                    partMaxActive=true; partMaxTimer=0
                    partMaxVec=(-tR*2.5+toTU*1.5).Unit*oSpd
                    sfIsAttacking=false; sfAttackTimer=0
                elseif trick<0.34 and not finish and dist<dS and not lungeFloatActive then
                    lungeFloatActive=true; lungeFloatTimer=0
                    sfDoJump(hum2,dist); sfIsAttacking=false; sfAttackTimer=0
                elseif trick<0.40 and not finish and not sprintLungeActive and dist<dS+3 then
                    sprintLungeActive=true; sprintLungeTimer=0
                    sfIsAttacking=false; sfAttackTimer=0
                elseif trick<0.44 and not finish and math.random()<0.35 and not overheadBaitActive then
                    overheadBaitActive=true; overheadBaitTimer=0
                    sfIsAttacking=false; sfAttackTimer=0
                else
                    sfNextAttack=finish and 0.17 or base
                end
                if not sfHasFloor(tPos+toTU*3) and dist<dS+2 and math.random()<0.28 then
                    edgePushActive=true; edgePushTimer=0
                    sfIsAttacking=false; sfAttackTimer=0
                end
            end
            if sfIsAttacking then
                if sfAttackPhase==0 then
                    local dDir=sfAttackDir
                    if dDir~=2 then
                        if espd>2.0 then
                            if anticipateTimer>0 then dDir=anticipateDir>=0 and 1 or -1
                            elseif eLV<-2.0 then dDir=1
                            elseif eLV>2.0 then dDir=math.random()<0.78 and 1 or -1 end
                        else dDir=math.random()<0.72 and 1 or -1 end
                    end
                    local sD=tR*dDir*-1
                    local dTT=(myFlat-tFlat).Magnitude
                    local mv
                    if eLunge then
                        mv=((-tR)*3.2+toMeU*0.4).Unit*oSpd
                    elseif dDir==2 then
                        local t=sfAttackTimer
                        if t<0.07 then sfDoJump(hum2,dist) end
                        local sa=math.min(t/0.44,1.0)*math.pi
                        mv=Vector3.new(
                            toTU.X*math.cos(sa)-toTU.Z*math.sin(sa),0,
                            toTU.X*math.sin(sa)+toTU.Z*math.cos(sa)
                        )*oSpd
                        if sfAttackTimer>=0.78 then sfAttackPhase=1 end
                    elseif dDir==1 then
                        if sfAttackTimer>=0.86 then
                            sfAttackPhase=1
                        else
                            local t=sfAttackTimer
                            if t<0.07 then sfDoJump(hum2,dist) end
                            local cv=math.min(t/0.46,1.0)
                            mv=toTU*((1-cv)*9+2)+sD*(cv*oSpd*1.82)
                            if comboCount>=2 then mv=mv+toTU*2.8 end
                            if aboveEnemy then mv=mv+toTU*1.8 end
                        end
                    else
                        local t=math.min(sfAttackTimer/math.max(sfAttackDur,0.01),1)
                        mv=toTU*((1-t)*3+1.5)+sD*(t*oSpd*0.84)
                        if sfAttackTimer>=sfAttackDur then sfAttackPhase=1 end
                    end
                    if dist<(isR and 8 or tipRangeMin+0.5) then
                        sfFishTimer=sfFishTimer+dt
                        local fi=isR and 0.038 or 0.065
                        if sfFishTimer>=fi then sfFishTimer=0; sfStrafePhase=sfStrafePhase+1 end
                        local fs=(sfStrafePhase%2==0) and 1 or -1
                        local fm=sfStrafePhase%5==0 and 1.2 or 2.2
                        if mv then mv=mv+myR*fs*fm end
                    end
                    if mv and mv.Magnitude>0.1 and dTT>2 then
                        if sfCheckWall(myPos,myPos+mv.Unit*4) then
                            sfSmoothMove(hum2,root2,myPos+sfWallAvoid(myPos,root2)*4+noise)
                        else
                            sfSmoothMove(hum2,root2,myPos+mv+noise)
                        end
                    end
                    local swExtra=anticipateTimer>0 and 1.0 or (math.random()<0.25 and -1 or 0)
                    local sMax=swMx+swExtra
                    if dRH<=sMax and dRH>=swMn then
                        local et=ch2:FindFirstChildWhichIsA("Tool")
                        if et and et.Parent==ch2 then
                            pcall(function() et:Activate();et:Deactivate() end)
                            sfLastSwing=now; swingCt=swingCt+1
                            hitStreak=hitStreak+1; comboCount=comboCount+1; lastHitTime=now
                            aggression=math.min(aggression+0.1,1.0)
                        end
                        sfAttackPhase=1; sfHitAndRun=true; sfHitAndRunTimer=0
                    end
                    if dRH<2.5 then sfAttackPhase=1 end
                else
                    local rs=botLow and rDist*1.4 or (comboCount>=2 and rDist*0.60 or rDist)
                    local rd=(math.random()<0.4) and (toMeU*0.3+(-tR)*2.3).Unit or (toMeU*0.6+(-tR)*1.8).Unit
                    sfSmoothMove(hum2,root2,myPos+rd*(rs+sfAdaptCaution*0.32)+noise)
                    if sfAttackTimer>=sfAttackDur+0.16 then
                        sfIsAttacking=false
                        sfNextAttack=finish and 0.17 or (dAMin+math.random()*(dAMax-dAMin))
                        sfAttackTimer=0
                    end
                end
                return
            end
            if not finish and bType==0 and not sfIsAttacking and bCd<=0 then
                local bi=isD and math.random(10,24)*0.1 or isR and math.random(45,85)*0.1 or math.random(18,40)*0.1
                if bTimer>bi and dist<dS+7 then
                    if sfEnemyPattern==3 then bType=3
                    elseif sfEnemyPattern==2 then bType=1
                    elseif sfEnemyPattern==4 then bType=2
                    elseif sfEnemyPattern==1 then bType=3
                    else bType=math.random(1,3) end
                    bDur=bType==2 and 0.34 or bType==3 and 0.18 or math.random(2,5)*0.1
                    bTimer=0
                    if math.random()<0.20 and not stepbackActive then
                        stepbackActive=true; stepbackTimer=0
                    end
                end
            end
            if bType>0 then
                bDur=bDur-dt
                local myRF=Vector3.new(root2.CFrame.RightVector.X,0,root2.CFrame.RightVector.Z)
                if bType==1 then
                    sfSmoothMove(hum2,root2,myPos+toMeU*3.0+noise)
                elseif bType==2 then
                    if bDur>0.17 then sfSmoothMove(hum2,root2,myPos-myRF*4.5+noise)
                    else sfSmoothMove(hum2,root2,myPos+myRF*6.5+noise) end
                elseif bType==3 then
                    sfSmoothMove(hum2,root2,myPos+(-toMeU*1.4+(-tR)*1.3).Unit*3+noise)
                end
                if eLunge or cw>0 then
                    sfDoJump(hum2,dist)
                    sfIsAttacking=true; sfAttackPhase=0; sfAttackTimer=0
                    sfAttackDir=1; sfAttackDur=0.62; sfNextAttack=0
                    bType=0; bCd=math.random(10,28)*0.1; cw=0; return
                end
                if bDur<=0 then bType=0; bCd=math.random(6,18)*0.1; bTimer=0 end
                return
            end
            if (botLow or (isD and sfEnemyPattern==2)) and not sfIsAttacking and dist<dS+2 and dist>7 then
                sfSmoothMove(hum2,root2,myPos+(toMeU*1.4+(-tR)*1.1).Unit*3.5+noise)
                return
            end
            local cb=eRV<-3 and math.clamp(-eRV/18,0,0.85) or 0
            local ml=math.clamp(dist/35,0.02,0.09)
            local tPP=tPos+(fv*ml)
            local fEF=Vector3.new((myPos-tPP).X,0,(myPos-tPP).Z)
            local dTT2=fEF.Magnitude
            local rU=dTT2>0.1 and fEF.Unit or Vector3.new(1,0,0)
            local tan=Vector3.new(-rU.Z,0,rU.X)
            if orbitRev then tan=-tan end
            if tan:Dot(-tR)*oDir<0 then tan=-tan end
            if tan:Dot(-tR)<0.18 then tan=(tan-tR*0.8).Unit end
            if espd>2.0 then
                if eLV>2.0 then tan=(tan-tER*math.clamp(eLV/9,0.3,1.0)).Unit
                elseif eLV<-2.0 then
                    local c=isR and 0.75 or 0.35
                    tan=(tan+tER*math.clamp(-eLV/10,0.2,c)).Unit
                end
            end
            if isD and eRV>4 and dist<dS+2 then tan=(rU*1.9+tan).Unit end
            if cb>0 then tan=(tan+tEU*cb*(isR and 1.6 or 1.0)).Unit end
            if revengeMode then tan=(tan+toTU*0.55).Unit end
            if aboveEnemy then tan=(tan+toTU*0.42).Unit end
            if not orbitRev and math.random()<0.002 then
                orbitRev=true; orbitRevTimer=math.random(3,6)*0.1
            end
            local t3=now+sfNoiseOff
            local wv=math.sin(t3*0.62)*0.14+math.sin(t3*1.36+1.1)*0.06
            local wt=(tan+rU*wv).Unit
            local sc=dist<9 and 1.35 or 1.0
            local mv2
            if tooFar then
                mv2=(-rU*2.8+(-tR)*1.0+wt*0.3).Unit*(oSpd*2.0)
            elseif dTT2<7 then mv2=(rU*0.9+wt*2.2).Unit*oSpd
            elseif dTT2>13 then mv2=(-rU*3.0+(-tR)*1.1+wt*0.2).Unit*(oSpd*1.9)
            elseif dTT2>11 then mv2=(-rU*0.9+wt*2.0).Unit*(oSpd*1.15)
            else mv2=(wt*2.4+(-rU)*0.4).Unit*(oSpd*sc) end
            if sfCheckWall(myPos,myPos+mv2.Unit*4) then
                sfSmoothMove(hum2,root2,myPos+sfWallAvoid(myPos,root2)*5+noise)
            else
                sfSmoothMove(hum2,root2,myPos+mv2+noise)
            end
        end)
    end)
end
player.CharacterAdded:Connect(function()
    if sfEnabled then task.wait(1); task.spawn(sfStartBot) end
end)
task.spawn(function()
    while true do task.wait(0.001)
        if sfAutoLunge then
            local ch=player.Character
            if ch then
                local et=ch:FindFirstChildWhichIsA("Tool")
                if et and et.Parent==ch then pcall(function() et:Activate() et:Deactivate() end) end
            end
        end
    end
end)
local SF_FULL_H=460; local SF_MINI_H=40; local sfIsMin=false
local sfPanel=Instance.new("Frame",ScreenGui)
sfPanel.Name="SFBotPanel"; sfPanel.Size=UDim2.new(0,200,0,SF_FULL_H)
sfPanel.Position=UDim2.new(0.5,14,0.05,0); sfPanel.BackgroundColor3=Color3.fromRGB(15,15,20)
sfPanel.BackgroundTransparency=0; sfPanel.BorderSizePixel=0; sfPanel.ClipsDescendants=true
local sfCorner=Instance.new("UICorner",sfPanel); sfCorner.CornerRadius=UDim.new(0,7)
local function sfMakeBtn(text,posY,color)
    local b=Instance.new("TextButton",sfPanel)
    b.Size=UDim2.new(1,-10,0,26); b.Position=UDim2.new(0,5,0,posY)
    b.BackgroundColor3=color; b.TextColor3=Color3.fromRGB(255,255,255)
    b.Text=text; b.TextSize=13; b.Font=Enum.Font.GothamBold
    b.BorderSizePixel=0; b.AutoButtonColor=false
    Instance.new("UICorner",b).CornerRadius=UDim.new(0,5)
    return b
end
local function sfMakeLabel(text,posY,size)
    local l=Instance.new("TextLabel",sfPanel)
    l.Size=UDim2.new(1,-10,0,size or 18); l.Position=UDim2.new(0,5,0,posY)
    l.BackgroundTransparency=1; l.TextColor3=Color3.fromRGB(180,180,180)
    l.Text=text; l.TextSize=12; l.Font=Enum.Font.Gotham
    l.TextXAlignment=Enum.TextXAlignment.Left
    return l
end
local sfTitleBar=Instance.new("Frame",sfPanel)
sfTitleBar.Size=UDim2.new(1,0,0,32); sfTitleBar.BackgroundColor3=Color3.fromRGB(25,25,35)
sfTitleBar.BorderSizePixel=0
Instance.new("UICorner",sfTitleBar).CornerRadius=UDim.new(0,7)
local sfTitle=Instance.new("TextLabel",sfTitleBar)
sfTitle.Size=UDim2.new(1,-40,1,0); sfTitle.Position=UDim2.new(0,8,0,0)
sfTitle.BackgroundTransparency=1; sfTitle.TextColor3=Color3.fromRGB(255,255,255)
sfTitle.Text="SF BOT"; sfTitle.TextSize=14; sfTitle.Font=Enum.Font.GothamBold
sfTitle.TextXAlignment=Enum.TextXAlignment.Left
local sfMinBtn=Instance.new("TextButton",sfTitleBar)
sfMinBtn.Size=UDim2.new(0,28,0,22); sfMinBtn.Position=UDim2.new(1,-32,0,5)
sfMinBtn.BackgroundColor3=Color3.fromRGB(50,50,65); sfMinBtn.TextColor3=Color3.fromRGB(255,255,255)
sfMinBtn.Text="-"; sfMinBtn.TextSize=16; sfMinBtn.Font=Enum.Font.GothamBold; sfMinBtn.BorderSizePixel=0
Instance.new("UICorner",sfMinBtn).CornerRadius=UDim.new(0,4)
local sfBtnToggle  = sfMakeBtn("SF Bot: OFF",     36, Color3.fromRGB(50,50,60))
local sfBtnTeam    = sfMakeBtn("Team Check: ON",   66, Color3.fromRGB(0,100,160))
local sfBtnFriend  = sfMakeBtn("Friend Check: OFF",96, Color3.fromRGB(50,50,60))
local sfBtnLunge   = sfMakeBtn("Auto Lunge: ON",  126, Color3.fromRGB(0,120,80))
local sfModeLabel  = sfMakeLabel("Mode:",           158)
local sfModeBtns   = {}
local sfModeNames  = {"Default","Defensive","Rusher"}
local sfModeColors = {Color3.fromRGB(60,60,80),Color3.fromRGB(0,100,160),Color3.fromRGB(160,50,50)}
for i=1,3 do
    local mb=Instance.new("TextButton",sfPanel)
    mb.Size=UDim2.new(0,58,0,22); mb.Position=UDim2.new(0,5+(i-1)*63,0,174)
    mb.BackgroundColor3=i==1 and sfModeColors[1] or Color3.fromRGB(35,35,45)
    mb.TextColor3=Color3.fromRGB(255,255,255); mb.Text=sfModeNames[i]
    mb.TextSize=11; mb.Font=Enum.Font.GothamBold; mb.BorderSizePixel=0
    Instance.new("UICorner",mb).CornerRadius=UDim.new(0,4)
    sfModeBtns[i]=mb
end
local sfPlayersLabel = sfMakeLabel("Players:",      204)
local sfPlayerList   = Instance.new("Frame",sfPanel)
sfPlayerList.Size=UDim2.new(1,-10,0,130); sfPlayerList.Position=UDim2.new(0,5,0,218)
sfPlayerList.BackgroundColor3=Color3.fromRGB(22,22,30); sfPlayerList.BorderSizePixel=0
Instance.new("UICorner",sfPlayerList).CornerRadius=UDim.new(0,4)
local sfPlayerLayout=Instance.new("UIListLayout",sfPlayerList)
sfPlayerLayout.SortOrder=Enum.SortOrder.Name; sfPlayerLayout.Padding=UDim.new(0,2)
local sfPrioLabel = sfMakeLabel("Priority:",        356)
local sfWhiteLabel = sfMakeLabel("Whitelist:",      388)
local function sfUpdatePlayerList()
    for _,c in ipairs(sfPlayerList:GetChildren()) do
        if c:IsA("TextButton") then c:Destroy() end
    end
    for _,p in ipairs(game:GetService("Players"):GetPlayers()) do
        if p~=game:GetService("Players").LocalPlayer then
            local pb=Instance.new("TextButton",sfPlayerList)
            pb.Size=UDim2.new(1,0,0,22); pb.BackgroundTransparency=1
            pb.TextColor3=Color3.fromRGB(200,200,200); pb.Text=p.Name
            pb.TextSize=11; pb.Font=Enum.Font.Gotham; pb.BorderSizePixel=0
            pb.TextXAlignment=Enum.TextXAlignment.Left
            local px=Instance.new("UIPadding",pb); px.PaddingLeft=UDim.new(0,6)
            pb.MouseButton1Click:Connect(function()
                local nm=p.Name:lower()
                local inPrio=false
                for i,pt in ipairs(sfPriorityTargets) do
                    if pt:lower()==nm then table.remove(sfPriorityTargets,i); inPrio=true; break end
                end
                if not inPrio then table.insert(sfPriorityTargets,p.Name) end
                sfUpdatePlayerList()
            end)
            pb.MouseButton2Click:Connect(function()
                local nm=p.Name:lower()
                local inWl=false
                for i,wn in ipairs(sfWhitelistNames) do
                    if wn:lower()==nm then table.remove(sfWhitelistNames,i); inWl=true; break end
                end
                if not inWl then table.insert(sfWhitelistNames,p.Name) end
                sfUpdatePlayerList()
            end)
            local inPrio=false
            for _,pt in ipairs(sfPriorityTargets) do if pt:lower()==p.Name:lower() then inPrio=true end end
            local inWl=false
            for _,wn in ipairs(sfWhitelistNames) do if wn:lower()==p.Name:lower() then inWl=true end end
            if inPrio then pb.TextColor3=Color3.fromRGB(255,180,0)
            elseif inWl then pb.TextColor3=Color3.fromRGB(100,200,100) end
        end
    end
end
sfUpdatePlayerList()
game:GetService("Players").PlayerAdded:Connect(sfUpdatePlayerList)
game:GetService("Players").PlayerRemoving:Connect(sfUpdatePlayerList)
local function sfSetMode(m)
    sfBotMode=m-1
    for i,b in ipairs(sfModeBtns) do
        b.BackgroundColor3=i==m and sfModeColors[m] or Color3.fromRGB(35,35,45)
    end
end
sfSetMode(1)
sfBtnToggle.MouseButton1Click:Connect(function()
    sfEnabled=not sfEnabled
    if sfEnabled then
        sfBtnToggle.Text="SF Bot: ON"; sfBtnToggle.BackgroundColor3=Color3.fromRGB(0,150,80)
        task.spawn(sfStartBot)
    else
        sfBtnToggle.Text="SF Bot: OFF"; sfBtnToggle.BackgroundColor3=Color3.fromRGB(50,50,60)
        sfStopBot()
    end
end)
sfBtnTeam.MouseButton1Click:Connect(function()
    sfTeamCheck=not sfTeamCheck
    sfBtnTeam.Text=sfTeamCheck and "Team Check: ON" or "Team Check: OFF"
    sfBtnTeam.BackgroundColor3=sfTeamCheck and Color3.fromRGB(0,100,160) or Color3.fromRGB(50,50,60)
end)
sfBtnFriend.MouseButton1Click:Connect(function()
    sfFriendCheck=not sfFriendCheck
    sfBtnFriend.Text=sfFriendCheck and "Friend Check: ON" or "Friend Check: OFF"
    sfBtnFriend.BackgroundColor3=sfFriendCheck and Color3.fromRGB(0,100,160) or Color3.fromRGB(50,50,60)
end)
sfBtnLunge.MouseButton1Click:Connect(function()
    sfAutoLunge=not sfAutoLunge
    sfBtnLunge.Text=sfAutoLunge and "Auto Lunge: ON" or "Auto Lunge: OFF"
    sfBtnLunge.BackgroundColor3=sfAutoLunge and Color3.fromRGB(0,120,80) or Color3.fromRGB(50,50,60)
end)
for i,mb in ipairs(sfModeBtns) do
    mb.MouseButton1Click:Connect(function() sfSetMode(i) end)
end
local dragging=false; local dragStart; local startPos
sfTitleBar.InputBegan:Connect(function(inp)
    if inp.UserInputType==Enum.UserInputType.MouseButton1 then
        dragging=true; dragStart=inp.Position; startPos=sfPanel.Position
    end
end)
sfTitleBar.InputEnded:Connect(function(inp)
    if inp.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end
end)
game:GetService("UserInputService").InputChanged:Connect(function(inp)
    if dragging and inp.UserInputType==Enum.UserInputType.MouseMovement then
        local delta=inp.Position-dragStart
        sfPanel.Position=UDim2.new(startPos.X.Scale,startPos.X.Offset+delta.X,startPos.Y.Scale,startPos.Y.Offset+delta.Y)
    end
end)
local sfTweenInfo=TweenInfo.new(0.25,Enum.EasingStyle.Quad,Enum.EasingDirection.Out)
sfMinBtn.MouseButton1Click:Connect(function()
    sfIsMin=not sfIsMin
    sfMinBtn.Text=sfIsMin and "+" or "-"
    local tgt=sfIsMin and SF_MINI_H or SF_FULL_H
    TweenService:Create(sfPanel,sfTweenInfo,{Size=UDim2.new(0,200,0,tgt)}):Play()
end)
player.CharacterAdded:Connect(function()
    if sfEnabled then task.wait(1); task.spawn(sfStartBot) end
end)
