with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Doubly_Linked_Lists;
with Ada.Containers.Ordered_Maps;
with Ada.Containers.Ordered_Sets;
with Ada.Containers.Synchronized_Queue_Interfaces;
with Ada.Containers.Unbounded_Synchronized_Queues;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_12 is

   subtype Room_Ids is Character;
   Top_Room : constant Room_Ids := 'T';

   subtype Levels is Natural range 0 .. 9;
   --  Problem definition, base room 0, first recursion is 1, 8 recursive
   --  levels followed by one mundane level.

   subtype Ordinates is Natural; -- Provides a guard band one element wide.
   type Coordinates is record
      X, Y : Ordinates;
   end record; -- Coordinates

   function "<" (Left, Right : Coordinates) return Boolean is
      (Left.X < Right.X or else (Left.X = Right.X and then Left.Y < Right.Y));

   type Directions is (Left, Up, Down, Right);
   subtype Offset_Ordinates is Integer range -1 .. 1;
   type Offset_Coordinates is record
      X, Y : Offset_Ordinates;
   end record; -- Offset_Coordinates
   Offset : constant array (Directions) of Offset_Coordinates :=
     [Up => (0, -1), Down => (0, 1), Left => (-1, 0), Right => (1, 0)];

   type Openings is array (Directions) of Coordinates;

   function "+" (Left : Coordinates;
                 Right : Offset_Coordinates) return Coordinates is
      ((Left.X + Right.X, Left.Y + Right.Y));

   package R_Room_Maps is new
     Ada.Containers.Ordered_Maps (Coordinates, Room_Ids);
   use R_Room_Maps;

   package Room_Sets is new Ada.Containers.Ordered_Sets (Coordinates);
   use Room_Sets;

   type Visit_Keys is record
      Position : Coordinates;
      Enter_Dir : Directions;
   end record; -- Visit_Keys

   function "<" (Left, Right : Visit_Keys) return Boolean is
     (Left.Position < Right.Position or else
      (Left.Position = Right.Position and then
       Left.Enter_Dir < Right.Enter_Dir));

   package Visit_Sets is new Ada.Containers.Ordered_Sets (Visit_Keys);
   use Visit_Sets;

   subtype Distances is Long_Long_Integer range 0 .. Long_Long_Integer'Last;

   type Path_Keys is record
      Enter_Dir, Exit_Dir : Directions;
   end record; -- Path Keys

   function "<" (Left, Right : Path_Keys) return Boolean is
      (Left.Enter_Dir < Right.Enter_Dir or else
       (Left.Enter_Dir = Right.Enter_Dir and then
        Left.Exit_Dir < Right.Exit_Dir));

   type Route_Elements is record
      Room_Id : Room_Ids;
      Exit_Dir : Directions;
      --  Steps to the Left may be required within a room although the overall
      --  movement is heading Right.
   end record; -- Route_Elements

   package Routes is new Doubly_Linked_Lists (Route_Elements);
   use Routes;

   package Route_Stores is new
     Ada.Containers.Ordered_Maps (Path_Keys, Routes.List);
   use Route_Stores;

   package Distance_Stores is new
     Ada.Containers.Ordered_Maps (Path_Keys, Distances);
   use Distance_Stores;

   type Base_Rooms is record
      Recursive : R_Room_Maps.Map := R_Room_Maps.Empty_Map;
      Mundane : Room_Sets.Set := Room_Sets.Empty_Set;
      --  The set of all path elements in the mundane room.
      Distance_Store : Distance_Stores.Map := Distance_Stores.Empty_Map;
      Route_Store : Route_Stores.Map := Route_Stores.Empty_Map;
   end record; -- Base_Rooms

   package Room_Stores is new
     Ada.Containers.Ordered_Maps (Room_Ids, Base_Rooms);
   use Room_Stores;

   procedure Read_Input (Room_Store : out Room_Stores.Map;
                         X_Size, Y_Size : out Ordinates;
                         Max_Level : out Levels) is

      --  Input format, repeated for each room:
      --
      --  Room "N":
      --  <blank>
      --  square grid of room names (recursive mode)
      --  <blank>
      --  square grid of '#' and '.' (mundane mode)
      --  <blank>
      --
      --  Coordinates start at 1, leaving 0 as a guard band; X and Y in
      --  Base_Rooms hold the room width and height.

      type Read_States is (Seek_Name, Seek_Recursive, In_Recursive,
                           In_Mundane);

      Room_Header : constant String := "Room """;

      procedure Store_Room (Name : Room_Ids; Room : Base_Rooms) is

      begin -- Store_Room
         if Contains (Room_Store, Name) then
            raise Program_Error with "Duplicate room """ & Name & """";
         end if; -- Contains (Room_Store, Name)
         Insert (Room_Store, Name, Room);
      end Store_Room;

      Input_File : File_Type;
      Text : Unbounded_String;
      State : Read_States := Seek_Name;
      Name : Room_Ids := ' ';
      Room : Base_Rooms;
      Y : Ordinates := 0;

   begin -- Read_Input
      X_Size := 0;
      Y_Size := 0;
      Room_Store := Room_Stores.Empty_Map;
      Max_Level := Levels'Last;
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_12.txt");
      else
         Open (Input_File, In_File, Argument (1));
         --  Allow processing of worked example with two levels
         if Argument_Count > 1 then
            Max_Level := Levels'Value (Argument (2));
         end if; -- Argument_Count
      end if; -- Argument_Count = 0
      while not End_Of_File (Input_File) loop
         Get_Line (Input_File, Text);
         case State is
            when Seek_Name =>
               if Length (Text) > Room_Header'Length and then
                 Slice (Text, 1, Room_Header'Length) = Room_Header
               then
                  Name := Element (Text, Room_Header'Length + 1);
                  Room := (others => <>);
                  State := Seek_Recursive;
               elsif Length (Text) > 0 then
                  raise Program_Error with "Expected room header, found """
                    & To_String (Text) & """";
               end if; -- Length (Text) > Room_Header'Length and then ...
            when Seek_Recursive =>
               if Length (Text) > 0 then
                  Y := 0;
                  State := In_Recursive;
               end if; -- Length (Text) > 0
            when In_Recursive | In_Mundane =>
               null;
         end case; -- State

         case State is
            when In_Recursive =>
               if Length (Text) = 0 then
                  if Y_Size = 0 then
                     Y_Size := Y;
                  end if; -- Y_Size = 0
                  Y := 0;
                  State := In_Mundane;
               else
                  Y := Y + 1;
                  if X_Size = 0 then
                     X_Size := Length (Text);
                  elsif X_Size /= Length (Text) then
                     raise Program_Error with "Room """ & Name &
                       """ recursive row" & Y'Img & " has inconsistent length";
                  end if; -- X_Size = 0
                  for X in Ordinates range 1 .. Length (Text) loop
                     Insert (Room.Recursive, (X, Y), Element (Text, X));
                  end loop; -- X in Ordinates range 1 .. Length (Text)
               end if; -- Length (Text) = 0
            when In_Mundane =>
               if Length (Text) = 0 then
                  if Y > 0 then
                     --  Blank line ends the mundane grid; a blank line
                     --  before any mundane rows is ignored.
                     if Y /= Y_Size then
                        raise Program_Error with "Room """ & Name &
                          """ mundane height differs from recursive height";
                     end if; -- Y /= Y_Size
                     Store_Room (Name, Room);
                     State := Seek_Name;
                  end if; -- Y > 0
               else
                  Y := Y + 1;
                  if Length (Text) /= X_Size then
                     raise Program_Error with "Room """ & Name &
                       """ mundane row" & Y'Img & " has inconsistent length";
                  end if; -- Length (Text) /= X_Size
                  for X in Ordinates range 1 .. Length (Text) loop
                     case Element (Text, X) is
                        when '.' =>
                           Insert (Room.Mundane, (X, Y));
                        when '#' =>
                           null;
                        when others =>
                           raise Program_Error with "Room """ & Name &
                             """ unexpected mundane character '" &
                             Element (Text, X) & "'";
                     end case; -- Element (Text, X)
                  end loop; -- X in Ordinates range 1 .. Length (Text)
               end if; -- Length (Text) = 0
            when Seek_Name | Seek_Recursive =>
               null;
         end case; -- State
      end loop; -- not End_Of_File (Input_File)
      Close (Input_File);
      --  The final room may not be followed by a blank line.
      if State = In_Mundane and then Y > 0 then
         if Y /= Y_Size then
            raise Program_Error with "Room """ & Name &
              """ mundane height differs from recursive height";
         end if; -- Y /= Y_Size
         Store_Room (Name, Room);
      elsif State /= Seek_Name then
         raise Program_Error with "Incomplete room """ & Name & """ at end";
      end if; -- State = In_Mundane and then Y > 0
      --  Every recursive template must only reference known rooms.
      for R in Iterate (Room_Store) loop
         for C in Iterate (Room_Store (R).Recursive) loop
            if not Contains (Room_Store, Element (C)) then
               raise Program_Error with "Room """ & Key (R) &
                 """ references unknown room """ & Element (C) & """";
            end if; -- not Contains (Room_Store, Element (C))
         end loop; -- C in Iterate (Room_Store (R).Recursive)
      end loop; -- R in Iterate (Room_Store)
   end Read_Input;

   procedure Update (Room_Store : in out Room_Stores.Map;
                     Opening : in Openings) is

      --  This procedure populates the Distance_Store of each base room.
      --  Providing a pre calculated shortest distance from each entry to each
      --  exit. There are two assumptions that is each room only four openings
      --  and no backtracking is required. Specifically there are no right to
      --  left steps between rooms.

      procedure Find_Path_M (Base_Room : in out Base_Rooms;
                             Path_Key : in Path_Keys;
                             Opening : in Openings) is

         type Q_Elements is record
            Position : Coordinates;
            Distance : Distances := 1; -- Count the entry point
         end record; -- Q_Elements

         package Q_Int is new
           Ada.Containers.Synchronized_Queue_Interfaces (Q_Elements);

         package Queues is new
           Ada.Containers.Unbounded_Synchronized_Queues (Q_Int);
         use Queues;

         Visited : Room_Sets.Set := Room_Sets.Empty_Set;
         Search_Q : Queues.Queue;
         Current, Next : Q_Elements;
         Np : Coordinates;
         Found : Boolean := False;

      begin -- Find_Path_M
         --  Find entry point
         Current.Position := Opening (Path_Key.Enter_Dir);
         if not Contains (Base_Room.Mundane, Current.Position) then
            raise Data_Error with "Entrance M not found " &
              Path_Key.Enter_Dir 'Img;
         end if; -- not Contains (Base_Room.Mundane, Current.Position)
         Include (Visited, Current.Position);
         Search_Q.Enqueue (Current);
         while Search_Q.Current_Use > 0 and then not Found loop
            Search_Q.Dequeue (Current);
            case Path_Key.Exit_Dir is
               when Up =>
                  Found := Current.Position = Opening (Down);
               when Down =>
                  Found := Current.Position = Opening (Up);
               when Left =>
                  Found := Current.Position = Opening (Right);
               when Right =>
                  Found := Current.Position = Opening (Left);
            end case; -- Path_Key.Exit_Dir
            if Found then
               Insert (Base_Room.Distance_Store, Path_Key, Current.Distance);
            else
               --  Continue searching
               for Dn in Directions loop
                  Np := Current.Position + Offset (Dn);
                  if Contains (Base_Room.Mundane, Np) and then
                    not Contains (Visited, Np)
                  then
                     Next.Position := Np;
                     Next.Distance := Current.Distance + 1;
                     Include (Visited, Np);
                     Search_Q.Enqueue (Next);
                  end if; -- Contains (Base_Room.Mundane, Np) and then ...
               end loop; -- Dn in Directions
            end if; -- Found
         end loop; -- Search_Q.Current_Use > 0 and then not Found
      end Find_Path_M;

      procedure Find_Path_R (Room_Store : in Room_Stores.Map;
                             Base_Room : in out Base_Rooms;
                             Path_Key : in Path_Keys;
                             Opening : in Openings) is

         --  Assumes that the route requested exists in the mundane room.

         --  Search state: standing in cell Position, having entered it moving
         --  Enter_Dir, Route holds the sub-rooms already left.

         type Q_Elements is record
            Position : Coordinates;
            Enter_Dir : Directions;
            Route : Routes.List;
         end record; -- Q_Elements

         package Q_Int is new
           Ada.Containers.Synchronized_Queue_Interfaces (Q_Elements);

         package Queues is new
           Ada.Containers.Unbounded_Synchronized_Queues (Q_Int);

         function Exists_M (Room_Id : in Room_Ids;
                            Di, Dn : in Directions) return Boolean is
           (Contains (Room_Store (Room_Id).Distance_Store, (Di, Dn)));
         --  A Mundane path must exist for a room to form part of a
         --  Recursive path.

         Visited : Visit_Sets.Set := Visit_Sets.Empty_Set;
         Search_Q : Queues.Queue;
         Current, Next : Q_Elements;
         Np, Exit_Cell : Coordinates;
         Id : Room_Ids;
         Found : Boolean := False;

      begin -- Find_Path_R
         case Path_Key.Exit_Dir is
            when Up =>
               Exit_Cell := Opening (Down);
            when Down =>
               Exit_Cell := Opening (Up);
            when Left =>
               Exit_Cell := Opening (Right);
            when Right =>
               Exit_Cell := Opening (Left);
         end case; -- Path_Key.Exit_Dir
         Current.Position := Opening (Path_Key.Enter_Dir);
         Current.Enter_Dir := Path_Key.Enter_Dir;
         Current.Route := Routes.Empty_List;
         if not Contains (Base_Room.Recursive, Current.Position) then
            raise Data_Error with "Entrance R not found " &
              Path_Key.Enter_Dir'Img;
         end if; -- not Contains (Base_Room.Recursive, Current.Position)
         Include (Visited, (Current.Position, Current.Enter_Dir));
         Search_Q.Enqueue (Current);
         while Search_Q.Current_Use > 0 and then not Found loop
            Search_Q.Dequeue (Current);
            Id := Base_Room.Recursive (Current.Position);
            for Dn in Directions loop
               if Exists_M (Id, Current.Enter_Dir, Dn) then
                  if Current.Position = Exit_Cell and then
                    Dn = Path_Key.Exit_Dir
                  then
                     Append (Current.Route, (Id, Dn));
                     Insert (Base_Room.Route_Store, Path_Key,
                             Copy (Current.Route));
                     Found := True;
                     exit;
                  end if; -- Current.Position = Exit_Cell and then ...
                  Np := Current.Position + Offset (Dn);
                  if Contains (Base_Room.Recursive, Np) and then
                    not Contains (Visited, (Np, Dn))
                  then
                     Next.Position := Np;
                     Next.Enter_Dir := Dn;
                     Next.Route := Copy (Current.Route);
                     Append (Next.Route, (Id, Dn));
                     Include (Visited, (Np, Dn));
                     Search_Q.Enqueue (Next);
                  end if; -- Contains (Base_Room.Recursive, Np) and then ...
               end if; -- Exists_M (Id, Current.Enter_Dir, Dn)
            end loop; -- Dn in Directions
         end loop; -- Search_Q.Current_Use > 0 and then not Found
      end Find_Path_R;

   begin -- Update
      for R of Room_Store loop
         Clear (R.Distance_Store);
         Clear (R.Route_Store);
         for Enter_Dir in Directions loop
            for Exit_Dir in Directions loop
               if not ((Enter_Dir = Up and then Exit_Dir = Down) or else
                       (Enter_Dir = Down and then Exit_Dir = Up) or else
                       (Enter_Dir = Left and then Exit_Dir = Right) or else
                       (Enter_Dir = Right and then Exit_Dir = Left))
                  --  No direct reversal s of direction
               then
                  Find_Path_M (R, (Enter_Dir, Exit_Dir), Opening);
               end if; -- not (Enter_Dir = Up and then Exit_Dir = Down) ...
            end loop; --  Exit_Dir in Directions
         end loop; --  Enter_Dir in Directions
      end loop; -- R of Room_Store
      --  All the mundane rooms must be processed before considering the paths
      --  through the recursive rooms.
      for R of Room_Store loop
         for D in Iterate (R.Distance_Store) loop
            --  Only look for recursive paths where they exist in the mundane
            --  room.
            Find_Path_R (Room_Store, R, Key (D), Opening);
         end loop; -- D in Iterate (R.Distance_Store)
      end loop; -- R of Room_Store
   end Update;

   function Expanded (Room_Store : in Room_Stores.Map;
                      Top_Level_Room : in Room_Ids;
                      Max_Level : in Levels) return Distances is

      --  The top level room is level 0; each element of its route is a room
      --  at level 1 and so on. Rooms at Max_Level are mundane and contribute
      --  their Distance_Store value. The exit direction from one room becomes
      --  the entrance direction for the next room. Results are cached because
      --  the same (room, path, level) recurs many times.

      subtype Depths is Levels range Levels'First .. Max_Level;

      type Cache_Keys is record
         Room_Id : Room_Ids;
         Path_Key : Path_Keys;
         Depth : Depths;
      end record; -- Cache_Keys

      function "<" (Left, Right : Cache_Keys) return Boolean is
        (Left.Room_Id < Right.Room_Id or else
         (Left.Room_Id = Right.Room_Id and then
          (Left.Path_Key < Right.Path_Key or else
           (Left.Path_Key = Right.Path_Key and then
            Left.Depth < Right.Depth))));

      package Caches is new
        Ada.Containers.Ordered_Maps (Cache_Keys, Distances);
      use Caches;

      Cache : Caches.Map := Caches.Empty_Map;

      function Length (Room_Id : in Room_Ids;
                       Path_Key : in Path_Keys;
                       Depth : in Depths) return Distances is

         Base_Room : Base_Rooms renames Room_Store (Room_Id);
         Enter_Dir : Directions := Path_Key.Enter_Dir;
         Result : Distances := 0;

      begin -- Length
         if Depth = Max_Level then
            if not Contains (Base_Room.Distance_Store, Path_Key) then
               raise Program_Error with "No mundane path in room """ &
                 Room_Id & """ " & Path_Key.Enter_Dir'Img & " ->" &
                 Path_Key.Exit_Dir'Img;
            end if; -- not Contains (Base_Room.Distance_Store, Path_Key)
            return Base_Room.Distance_Store (Path_Key);
         end if; -- Depth = Max_Level
         if Contains (Cache, (Room_Id, Path_Key, Depth)) then
            return Cache ((Room_Id, Path_Key, Depth));
         end if; -- Contains (Cache, (Room_Id, Path_Key, Depth))
         if not Contains (Base_Room.Route_Store, Path_Key) then
            raise Program_Error with "No recursive route in room """ &
              Room_Id & """ " & Path_Key.Enter_Dir'Img & " ->" &
              Path_Key.Exit_Dir'Img & " at level" & Depth'Img;
         end if; -- not Contains (Base_Room.Route_Store, Path_Key)
         for Re of Base_Room.Route_Store (Path_Key) loop
            Result := @ + Length (Re.Room_Id, (Enter_Dir, Re.Exit_Dir),
                                  Depth + 1);
            Enter_Dir := Re.Exit_Dir;
         end loop; -- Re of Base_Room.Route_Store (Path_Key)
         Insert (Cache, (Room_Id, Path_Key, Depth), Result);
         return Result;
      end Length;

   begin -- Expanded
      return Length (Top_Level_Room, (Right, Right), Levels'First) - 1;
      --  The -1 is to not count the entrance position as a step.
   end Expanded;

   Room_Store : Room_Stores.Map;
   X_Size, Y_Size : Ordinates;
   Opening : Openings;
   Max_Level : Levels;

begin -- December_12
   Read_Input (Room_Store, X_Size, Y_Size, Max_Level);
   --  Observation all openings are in the middle of each mundane room.
   --  Directions refer to the entry side mundane room, opposites apply
   --  for exit directions.
   Opening := [Left => (X_Size, (Y_Size + 1) / 2),
               Right => (1, (Y_Size + 1) / 2),
               Up => ((X_Size + 1) / 2, Y_Size),
               Down => ((X_Size + 1) / 2, 1)];
   Update (Room_Store, Opening);
   Put_Line ("Answer :" & Expanded (Room_Store, Top_Room, Max_Level)'Img);
   Put_CPU_Time;
end December_12;