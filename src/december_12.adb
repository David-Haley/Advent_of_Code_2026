with Ada.Text_IO; use Ada.Text_IO;
with Ada.Command_Line; use Ada.Command_Line;
with Ada.Text_IO.Unbounded_IO; use Ada.Text_IO.Unbounded_IO;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;
with Ada.Containers; use Ada.Containers;
with Ada.Containers.Ordered_Maps;
with Ada.Containers.Ordered_Sets;
with Ada.Containers.Synchronized_Queue_Interfaces;
with Ada.Containers.Unbounded_Synchronized_Queues;
with DJH.Execution_Time; use DJH.Execution_Time;

procedure December_12 is

   subtype Room_Ids is Character;
   Top_Room : constant Room_Ids := 'T';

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

   subtype Room_Directions is Directions range Up .. Right;

   function "+" (Left : Coordinates;
                 Right : Offset_Coordinates) return Coordinates is
      ((Left.X + Right.X, Left.Y + Right.Y));

   package R_Room_Maps is new
     Ada.Containers.Ordered_Maps (Coordinates, Room_Ids);
   use R_Room_Maps;

   package M_Room_Maps is new Ada.Containers.Ordered_Sets (Coordinates);
   --  The set of all path elements in the mundane room.
   use M_Room_Maps;

   subtype Distances is Long_Long_Integer range 0 .. Long_Long_Integer'Last;

   type Path_Keys is record
      Enter_Dir, Exit_Dir : Room_Directions;
   end record; -- Path Keys

   function "<" (Left, Right : Path_Keys) return Boolean is
      (Left.Enter_Dir < Right.Enter_Dir or else
       (Left.Enter_Dir = Right.Enter_Dir and then
        Left.Exit_Dir < Right.Exit_Dir));

   package Path_Stores is new
     Ada.Containers.Ordered_Maps (Path_Keys, Distances);
   use Path_Stores;

   type Base_Rooms is record
      Recursive : R_Room_Maps.Map := R_Room_Maps.Empty_Map;
      Mundane : M_Room_Maps.Set := M_Room_Maps.Empty_Set;
      Path_Store : Path_Stores.Map := Path_Stores.Empty_Map;
   end record; -- Base_Rooms

   package Room_Stores is new
     Ada.Containers.Ordered_Maps (Room_Ids, Base_Rooms);
   use Room_Stores;

   procedure Read_Input (Room_Store : out Room_Stores.Map;
                         X_Size, Y_Size : out Ordinates) is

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
      if Argument_Count = 0 then
         Open (Input_File, In_File, "december_12.txt");
      else
         Open (Input_File, In_File, Argument (1));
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
                     X_Size, Y_Size : in Ordinates) is

      --  This procedure populates the Path_Store of each base room.
      --  Providing a pre calculated shortest distance from each entry to each
      --  exit. There are two assumptions that is each room only four openings
      --  and no backtracking is required. Specifically there are no right to
      --  left steps between rooms.

      procedure Find_Path (Base_Room : in out Base_Rooms;
                          Path_Key : Path_Keys) is

         type Q_Elements is record
            Position : Coordinates;
            Distance : Distances := 0;
         end record; -- Q_Elements

         package Q_Int is new
           Ada.Containers.Synchronized_Queue_Interfaces (Q_Elements);

         package Queues is new
           Ada.Containers.Unbounded_Synchronized_Queues (Q_Int);
         use Queues;

         Visited : M_Room_Maps.Set := M_Room_Maps.Empty_Set;
         Search_Q : Queues.Queue;
         Current, Next : Q_Elements;
         Np : Coordinates;
         Found : Boolean := False;

      begin -- Find_Path
         --  Find entry point
         case Path_Key.Enter_Dir is
            when Down =>
               Current.Position := (1, 1);
               while not Contains (Base_Room.Mundane, Current.Position)
                 and then Current.Position.X < X_Size loop
                  Current.Position.X := @ + 1;
               end loop; -- not Contains (Base_Room.Mundane, Current.Position)
               if not Contains (Base_Room.Mundane, Current.Position) then
                  raise Data_Error with "Top entrance not found";
               end if; -- not Contains (Base_Room.Mundane, Current.Position)
            when Up =>
               Current.Position := (1, Y_Size);
               while not Contains (Base_Room.Mundane, Current.Position)
                 and then Current.Position.X < X_Size loop
                  Current.Position.X := @ + 1;
               end loop; -- not Contains (Base_Room.Mundane, Current.Position)
               if not Contains (Base_Room.Mundane, Current.Position) then
                  raise Data_Error with "Bottom entrance not found";
               end if; -- not Contains (Base_Room.Mundane, Current.Position)
            when Right =>
               Current.Position := (1, 1);
               while not Contains (Base_Room.Mundane, Current.Position)
                 and then Current.Position.Y < Y_Size loop
                  Current.Position.Y := @ + 1;
               end loop; -- not Contains (Base_Room.Mundane, Current.Position)
               if not Contains (Base_Room.Mundane, Current.Position) then
                  raise Data_Error with "Left entrance not found";
               end if; -- not Contains (Base_Room.Mundane, Current.Position)
         end case; -- Path_Key.Enter_Dir
         Include (Visited, Current.Position);
         Search_Q.Enqueue (Current);
         while Search_Q.Current_Use > 0 and then not Found loop
            Search_Q.Dequeue (Current);
            case Path_Key.Exit_Dir is
               when Up =>
                  Found := Current.Position.Y = 1;
               when Down =>
                  Found := Current.Position.Y = Y_Size;
               when Right =>
                  Found := Current.Position.X = X_Size;
            end case; -- Path_Key.Exit_Dir
            if Found then
               Insert (Base_Room.Path_Store, Path_Key, Current.Distance);
            else
               --  Contiue searching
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
      end Find_Path;

   begin -- Update
      for R of Room_Store loop
         Clear (R.Path_Store);
         for Enter_Dir in Room_Directions loop
            for Exit_Dir in Room_Directions loop
               if not ((Enter_Dir = Up and then Exit_Dir = Down) or else
                       (Enter_Dir = Down and then Exit_Dir = Up))
                  --  No direct reversal s of direction
               then
                  Find_Path (R, (Enter_Dir, Exit_Dir));
               end if; -- not (Enter_Dir = Up and then Exit_Dir = Down) ...
            end loop; -- Exit_Dir in Room_Directions
         end loop; -- Enter_Dir in Room_Directions
      end loop; -- R of Room_Store
   end Update;

   procedure Put (Room_Store : in Room_Stores.Map;
                  X_Size, Y_Size : Ordinates) is

      --  Displays the rooms in a similar format as the input file.
      --  Includes the Path_Store.

   begin -- Put
      for R in Iterate (Room_Store) loop
         declare -- declare Room
            Room : Base_Rooms renames Room_Store (R);
         begin -- declare Room
            New_Line;
            Put_Line ("Room """ & Key (R) & """:");
            New_Line;
            for Y in Ordinates range 1 .. Y_Size loop
               for X in Ordinates range 1 .. X_Size loop
                  Put (Element (Room.Recursive, (X, Y)));
               end loop; -- X in Ordinates range 1 .. X_Size
               New_Line;
            end loop; -- Y in Ordinates range 1 .. Y_Size
            New_Line;
            for Y in Ordinates range 1 .. Y_Size loop
               for X in Ordinates range 1 .. X_Size loop
                  if Contains (Room.Mundane, (X, Y)) then
                     Put ('.');
                  else
                     Put ('#');
                  end if; -- Contains (Room.Mundane, (X, Y))
               end loop; -- X in Ordinates range 1 .. X_Size
               New_Line;
            end loop; -- Y in Ordinates range 1 .. Y_Size
            New_Line;
            Put_Line ("Path_Store");
            for P in Iterate (Room.Path_Store) loop
               Put_Line (Key (P).Enter_Dir'Img & " -> " & Key (P).Exit_Dir'Img
                         & " :" & Element (P)'Img);
            end loop; -- P in Iterate (Room.Path_Store)
         end; -- declare Room
      end loop; -- R in Iterate (Room_Store)
      New_Line;
      Put_Line ("Room Size");
      Put_Line ("X_Size :" & X_Size'Img & " Y_Size :" & Y_Size'Img);
   end Put;

   Room_Store : Room_Stores.Map;
   X_Size, Y_Size : Ordinates;

begin -- December_12
   Read_Input (Room_Store, X_Size, Y_Size);
   Update (Room_Store, X_Size, Y_Size);
   Put (Room_Store, X_Size, Y_Size);
   Put_Line ("Answer :");
   Put_CPU_Time;
end December_12;